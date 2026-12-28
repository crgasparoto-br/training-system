"""Synthetic projection/decoding tests; no PostgreSQL subprocess."""
import unittest

from issue_559_c1_observations import (
    CATALOGS, ZERO_TABLES, ADMIN_QUERY, OWNER_QUERY, LEDGER_QUERY, READONLY,
    assemble, census_digest, parse_json, verify_census_source)
from issue_559_c1_boundary import FLAGS, ExpectedTarget, validate_observation

NOW = 100000
TAG = "123456abcdef"
BASE = dict(database="i559_empty_"+TAG, owner="i559_owner_"+TAG, databaseOid="10001",
            ownerOid="10002", postmasterStart="synthetic-start", version=160016,
            readOnly=True, snapshot="repeatable read", capturedMs=NOW-100)

class ObservationsTests(unittest.TestCase):
    def setUp(self):
        self.admin = BASE | {"cluster":"1234567890123456789", "localAdmin":True}
        self.owner = BASE | {"sessionOwner":BASE["owner"], "ownerOfDatabase":True,
          "ownerCanLogin":True, "serverAddress":"127.0.0.1", "serverPort":5432,
          "roleFlags":dict.fromkeys(FLAGS, False), "membershipCount":0, "otherSessions":0,
          "ledgerPresent":False}
        self.census = {k: {"count":1, "sha256":"a"*64} for k in CATALOGS} | dict.fromkeys(ZERO_TABLES, 0)

    def assembled(self, ledger=None):
        return assemble(self.admin, self.owner, self.census, ledger, NOW)

    def test_mapping(self):
        target = ExpectedTarget(TAG,self.admin["cluster"],"10001","10002","10003",BASE["postmasterStart"],NOW+100)
        validate_observation(target,self.assembled(),NOW)
        self.assertEqual(len(self.census),60)

    def test_admin_cluster_is_observed(self):
        self.assertEqual(self.assembled()["cluster"], self.admin["cluster"])

    def test_admin_wrong_database(self):
        self.admin["databaseOid"]="9999"
        with self.assertRaises(ValueError): self.assembled()

    def test_admin_not_socket(self):
        self.admin["localAdmin"]=False
        with self.assertRaises(ValueError): self.assembled()

    def test_owner_not_database_owner(self):
        self.owner["ownerOfDatabase"]=False
        with self.assertRaises(ValueError): self.assembled()

    def test_owner_not_login(self):
        self.owner["ownerCanLogin"]=False
        with self.assertRaises(ValueError): self.assembled()

    def test_membership(self):
        self.owner["membershipCount"]=1
        with self.assertRaises(ValueError): self.assembled()

    def test_missing_catalog_facet(self):
        del self.census["pg_shdepend"]
        with self.assertRaises(ValueError): self.assembled()

    def test_nonzero_zero_table(self):
        self.census["pg_user_mapping"]=1
        with self.assertRaises(ValueError): self.assembled()

    def test_wrong_type_zero(self):
        self.census["pg_subscription"]=False
        with self.assertRaises(ValueError): self.assembled()

    def test_census_changed(self):
        before=census_digest(self.census)
        self.census["pg_proc"]["sha256"]="b"*64
        self.assertNotEqual(before,census_digest(self.census))

    def test_census_order_independent(self):
        self.assertEqual(census_digest(self.census),census_digest(dict(reversed(list(self.census.items())))))

    def test_stale_admin(self):
        self.admin["capturedMs"]=NOW-10001
        with self.assertRaises(ValueError): self.assembled()

    def test_missing_ledger(self):
        self.owner["ledgerPresent"]=True
        with self.assertRaises(ValueError): self.assembled()

    def test_unexpected_ledger(self):
        with self.assertRaises(ValueError): self.assembled([])

    def test_duplicate_json_rejected(self):
        with self.assertRaises(ValueError): parse_json(b'{"a":1,"a":2}')

    def test_nonfinite_json_rejected(self):
        with self.assertRaises(ValueError): parse_json(b'{"a":NaN}')

    def test_wrong_census_source(self):
        with self.assertRaises(ValueError): verify_census_source(b"synthetic")

    def test_query_projection_no_raw_credentials_or_logs(self):
        self.assertIn("READ ONLY",READONLY)
        self.assertIn("pg_control_system",ADMIN_QUERY)
        self.assertNotIn("rolpassword",OWNER_QUERY)
        self.assertNotIn("pg_authid",OWNER_QUERY)
        self.assertIn("sha256",LEDGER_QUERY)
        self.assertNotIn("'logs',",LEDGER_QUERY)

if __name__ == "__main__":
    unittest.main()
