#!/usr/bin/env python3
"""Read-only CI comparator with frozen authorized #559 reference fingerprints."""
import collections, datetime, hashlib, json, re, sys, uuid
MIGRATION='20261223000000_issue_559_empty_install_v1'
MIGRATION_SHA='07516f87b8a11f09aa5cc3b265a57fd8373e221eba19090ef253722590577811'
ROLE_UNIVERSE='b46e853b13482cbbc28a8287778b40ed790f3d3728064deac888ad179b8fdd97'
SCHEMA_FINGERPRINT='53157c3923f59906525668fa640c3e21323fa1279bf0e07eb2475dd08ddb5756'
FACETS={
  "relationAcl": "b1717c0b1ab2c0dc648380af6256d2c7de5226d865beaad9015b79079c45d440",
  "routines": "c8f692dbc6198443e3730b0b9e1ae2dd88f2820b69b48e7091a82973802a00c9",
  "schemaAcl": "3f3de0dae1e10a4c5e379b27b4dc61693a9363452a9cce443c526ab33024d0f0",
  "policies": "4f53cda18c2baa0c0354bb5f9a3ecbe5ed12ab4d8e11ba873c2f11161202b945",
  "triggers": "dbcd84926a324a4022ece5786d306ec4ef5b32d0e25c2c9eb887eb08b8810699",
  "extensions": "4063873f3fe1ac2ac64679fbabfd6d983725747badfa8d1f2b71835a8d426a87",
  "sourceGlobalProtocols": "c052bf9d0d8a14f90b039678a4515850c8f40c7866eeabf6fbd054be7aa2b33c",
  "databaseAcl": "5d8d571eea3f39581dd554bda8b8f2addb90d28be17b754ae1d1a5de24b6ee1d"
}
APP_TABLES = [
    "AccessPermission", "AdipometryAssessment", "AdipometryAuditEvent", "AdipometryClinicalResponsibility", "AdipometryProtocol", "AdipometryProtocolApproval",
    "AdipometrySequence", "AgendaBooking", "Aluno", "AlunoAssessmentPlanItem", "AlunoExerciseProgress", "AlunoIntakeForm",
    "AlunoProfileReviewSettings", "AnthropometryAssessment", "AnthropometryAssessmentCorrection", "AnthropometryAssessmentLifecycle", "AnthropometryAssessmentValue", "AnthropometryObservation",
    "AnthropometrySegment", "AnthropometrySegmentCompletionRequirement", "Assessment", "AssessmentAuditLog", "AssessmentType", "Bank",
    "CapacityPlanningCycle", "CapacityPrescription", "CapacityPrescriptionAlertRecord", "CapacityPrescriptionGoalLink", "CapacityPrescriptionParameterSet", "CapacityPrescriptionSource",
    "CapacityPrescriptionVersion", "CapacityTechnicalCatalogItem", "CollaboratorContract", "CollaboratorFunctionOption", "ConsolidatedPrescription", "ConsolidatedPrescriptionCapacityBlock",
    "ConsolidatedPrescriptionDataRef", "ConsolidatedPrescriptionOperationalRelease", "ConsolidatedPrescriptionVersion", "Contract", "ContractAuditLog", "ContractDataCloneLog",
    "ContractSignature", "ContractTemplate", "ContractTemplateClause", "CyclicStimulus", "ExerciseLibrary", "ExerciseLibraryRevision",
    "ExerciseLibraryVersionProvenance", "FixedScheduleSlot", "GeneratedContract", "HourlyRateLevel", "Integration", "Macrocycle",
    "Macronutrients", "Mesocycle", "Microcycle", "Notification", "NotificationPreferences", "NutritionPlan",
    "NutritionWeekly", "Payment", "PeriodizationMatrix", "PeriodizationTemplate", "PostWorkoutFeedbackOperation", "PostWorkoutFeedbackRevision",
    "PreRegistrationGuardianAuthorization", "PreRegistrationInvite", "PreRegistrationInviteEvent", "PreWorkoutCheckIn", "PreWorkoutCheckInOperation", "ProfessionalActorMembership",
    "Professor", "ProfessorAvailability", "ProfessorManualItem", "Profile", "ProfileReviewPolicy", "ProgressMetric",
    "ProntuarioActivityHistory", "ProntuarioAnamnesisFollowUp", "ProntuarioDiscomfortEntry", "ProntuarioDiscomfortSnapshot", "ProntuarioGoal", "ProntuarioGoalCapacityClassification",
    "ProntuarioHistoryEvent", "ProntuarioMedicationProcedure", "ProntuarioPainCase", "ProntuarioPainFollowUp", "ProntuarioRecord", "ResistedStimulus",
    "ServiceCommercialOption", "ServiceOption", "ServicePlanComponent", "ServicePresentationItem", "StudentAssessmentMeasurement", "StudentAssessmentRecord",
    "StudentContract", "StudentExternalAccount", "StudentExternalActivity", "StudentFinancialProfile", "StudentHealthIntake", "StudentHealthIntakeRevision",
    "StudentLifecycleEvent", "StudentOnboardingProcess", "StudentParqDraft", "StudentParqLegacyRecord", "StudentParqProfessionalReview", "StudentParqSubmission",
    "StudentProfile", "StudentProfileAuditLog", "StudentProfileReview", "SubjectiveScaleItem", "Subscription", "TrainingExecution",
    "TrainingLibrary", "TrainingParameter", "TrainingPlan", "TrainingSpace", "User", "WorkoutCyclicStage",
    "WorkoutDay", "WorkoutDayCapacityOperationalBlock", "WorkoutDayCyclicOperationalBlock", "WorkoutExecution", "WorkoutExercise", "WorkoutExerciseBlock",
    "WorkoutExercisePlannedSet", "WorkoutReleasedExerciseSnapshot", "WorkoutResistanceGroup", "WorkoutResistanceGroupMember", "WorkoutSessionExecution", "WorkoutSessionExecutionItem",
    "WorkoutSessionExecutionOperation", "WorkoutSessionPauseInterval", "WorkoutSessionResistanceRest", "WorkoutSubstitution", "WorkoutTemplate",
]
DOLLAR = re.compile(r'\$(?:[a-zA-Z_][a-zA-Z_0-9]*)?\$')
HEADER = re.compile(r'^-- Name: ([^\n]+?); Type: ([^;\n]+); Schema: ([^;\n]+); Owner: ([^\n]+)\n--\n',re.M)
IDENT = r'(?:[a-zA-Z_]\w*|"(?:[^"]|"")+")'
SCHEMA_OBJECT = r'public\.' + IDENT
SHA = lambda b: hashlib.sha256(b).hexdigest()
def need(condition, reason):
    if not condition: raise ValueError(reason)
def dump_records(ddl):
    snippets = HEADER.split(ddl)
    need(len(snippets) > 1 and len(snippets) % 5 == 1, 'unexpected pg_dump headers')
    for j in range(1, len(snippets), 5):
        yield tuple(snippets[j:j+5])
def skip_comment(text, i):
    level=1
    i+=2
    while level and i<len(text):
        if text.startswith('/*',i): level+=1; i+=2
        elif text.startswith('*/',i): level-=1; i+=2
        else: i+=1
    need(not level,'unterminated comment')
    return i
def skip_quote(text, i):
    q=text[i]
    escaped=q=="'" and i>0 and text[i-1] in 'eE' and (i<=1 or not (text[i-2].isalnum() or text[i-2]=='_'))
    i+=1
    while i<len(text):
        if escaped and text[i]=='\\': i+=2
        elif text[i]==q:
            if i+1<len(text) and text[i+1]==q: i+=2
            else: return i+1
        else: i+=1
    raise ValueError('unterminated quote')
def skip_dollar(text, i):
    m=DOLLAR.match(text,i)
    if not m: return None
    j=text.find(m.group(0),m.end())
    need(j>=0,'unterminated dollar block')
    return j+len(m.group(0))
def top(text, separators):
    """Top-level statement/list separators, ignoring bodies and literals."""
    i=depth=0
    while i<len(text):
        ch=text[i]
        if text.startswith('--',i):
            j=text.find('\n',i+2)
            i=len(text) if j<0 else j+1
            continue
        if text.startswith('/*',i): i=skip_comment(text,i); continue
        if ch in "\"'": i=skip_quote(text,i); continue
        if ch=='$':
            j=skip_dollar(text,i)
            if j is not None: i=j; continue
        if ch=='(':
            if depth==0 and ch in separators: yield i
            depth+=1
        elif ch==')':
            depth-=1
            need(depth>=0,'unbalanced parens')
            if depth==0 and ch in separators: yield i
        elif depth==0 and ch in separators:
            yield i
        i+=1
    need(depth==0,'unbalanced parens')
def strip_prelude(s):
    return re.sub(r'^(?:[ \t\r\n]+|--[^\n]*(?:\n|$))*','',s)
def statements(s):
    s=re.sub(r'^\\unrestrict [A-Za-z0-9]+$', '',s,flags=re.M)
    j=0
    for i in top(s,';'):
        chunk=strip_prelude(s[j:i+1]).strip()
        if chunk: yield chunk
        j=i+1
    need(not strip_prelude(s[j:]).strip(),'surplus dump tail')
def detach(stmt):
    m=re.match(r'CREATE TABLE ('+SCHEMA_OBJECT+r') \(',stmt)
    need(m is not None,'unexpected table shape')
    par=list(top(stmt,'()')); need(len(par)==2 and stmt[par[1]:]==');','unexpected table suffix')
    inner=stmt[par[0]+1:par[1]]
    offsets=[-1,*top(inner,','),len(inner)]
    kept=[]; checks=[]
    for a,b in zip(offsets,offsets[1:]):
        field=inner[a+1:b].strip()
        if field.startswith('CONSTRAINT '):
            need(re.match(r'CONSTRAINT '+IDENT+r' CHECK \(',field),'unexpected inline constraint')
            checks.append('ALTER TABLE ONLY '+m[1]+' ADD '+field+';')
        else: kept.append(field)
    need(kept,'empty relation')
    return m[0]+'\n    '+',\n    '.join(kept)+'\n);', checks
def acl_semantics(entries, kind, owner, bound_db_owner=None):
    """Expand PG16 implicit ACLs only after caller proves no role custom defaults."""
    defaults={'database':('CTc','Tc'),'schema':('UC',''),'table':('arwdDxt',''),
              'sequence':('rwU',''),'routine':('X','X')}
    if entries is None:
        granted, public=defaults[kind]
        entries=[owner+'='+granted+'/'+owner]+(['='+public+'/'+owner] if public else [])
    need(isinstance(entries,list),'malformed ACL')
    result=[]
    for entry in entries:
        m=re.fullmatch(r'([a-zA-Z_0-9]*)=([A-Za-z*]+)/([a-zA-Z_0-9]+)',entry)
        need(m,'unrecognized ACL encoding')
        grantee,bits,grantor=m.groups()
        translate=lambda x:'@dbOwner' if x==(bound_db_owner or owner) else x or '@public'
        bits=re.findall(r'[A-Za-z]\*?',bits)
        need(len({x[0] for x in bits})==len(bits),'duplicate ACL bits')
        result.extend((translate(grantee),translate(grantor),x[0],x.endswith('*')) for x in bits)
    need(len(set(result))==len(result),'duplicate ACL record')
    return sorted(result)

def catalog_projection(c, owner):
    need(c['identity']['owner']==owner and c['identity']['current']==owner and c['identity']['session']==owner and c['identity']['readOnly'],
         'catalog role identity')
    need(c['defaultAcl']==[],'unexpected custom ACL defaults')
    tags=('relationAcl','routines','schemaAcl','policies','triggers','extensions','sourceGlobalProtocols')
    projected={}
    for tag in tags:
        group=[]
        for item in c[tag]:
            x=dict(item)
            if 'acl' in x:
                r=x['owner']
                rolekind='routine' if tag=='routines' else 'schema' if tag=='schemaAcl' else 'sequence' if x.get('kind')=='S' else 'table'
                x['acl']=acl_semantics(x['acl'],rolekind,r,owner)
                x['owner']='@dbOwner' if r==owner else r
                # schema ACL-owner can be genuine predefined pg_database_owner.
                if r!=owner: need(tag=='schemaAcl' and r=='pg_database_owner','unexpected owner')
            group.append(x)
        projected[tag]=sorted(group,key=lambda x:json.dumps(x,sort_keys=True,ensure_ascii=False))
    projected['databaseAcl']=acl_semantics(c['databaseAcl'],'database',owner)
    return projected

def schema_projection(ddl, owner):
    clauses=collections.Counter()
    owner_marker=' OWNER TO '+owner+';'
    for name,kind,schema,record_owner,part in dump_records(ddl):
        need(schema=='public' and record_owner==owner,'unexpected dump object owner')
        for s in statements(part):
            if s.endswith(owner_marker):
                need(s.startswith(('ALTER TYPE ','ALTER TABLE ','ALTER VIEW ','ALTER FUNCTION ')),'unknown owner DDL')
                continue
            if name in ('_prisma_migrations','_prisma_migrations _prisma_migrations_pkey'):
                need('_prisma_migrations' in s,'unknown prisma-ledger DDL')
                continue
            if s in ("SET default_tablespace = '';", 'SET default_table_access_method = heap;'): continue
            if kind=='TABLE':
                t,checks=detach(s); clauses['table',t]+=1
                for check in checks: clauses['check',check.strip()]+=1
            elif kind=='CHECK CONSTRAINT':
                clauses['check',re.sub(r'\n[ \t]+ADD CONSTRAINT ',' ADD CONSTRAINT ',s,count=1)]+=1
            elif kind=='ACL':
                need(s.startswith('REVOKE ALL ON FUNCTION public."createAdipometryDraft"(') and
                     s.endswith((' FROM '+owner+';',' FROM PUBLIC;')),'unexpected explicit column/object grant or revoke')
                if s.endswith(' FROM '+owner+';'): s=s[:-len(owner+';')]+'@dbOwner;'
                clauses['acl',s]+=1
            else:
                clauses[kind,s]+=1
    return clauses


def fingerprint(value):
    return SHA(json.dumps(value,sort_keys=True,separators=(',',':'),ensure_ascii=False).encode())
def actual_ledger(lines):
    need(len(lines)==1,'one-new-actual-ledger-row')
    row=json.loads(lines[0])
    uid=uuid.UUID(row['id'])
    start=datetime.datetime.fromisoformat(row['started'])
    stop=datetime.datetime.fromisoformat(row['finished'])
    need(uid.int>0 and row['name']==MIGRATION and row['checksum']==MIGRATION_SHA and row['steps']==1 and
         row['rolledBack'] is None and start.tzinfo is not None and stop>=start,'new-lineage-ledger-fields')
    return row
def candidate_identity(c,owner,db):
    need(re.fullmatch(r'i559_owner_[0-9a-f]{12}',owner) and db=='i559_empty_'+owner[-12:],'fixture-name-bind')
    d=c['identity']
    need(d['database']==db and d['owner']==d['current']==d['session']==owner and d['serverVersion']==160016 and
         d['readOnly'] is True and d['superuser'] is False,'ordinary-candidate-identity')
    roles=[r for r in c['roles'] if r['name']==owner]
    need(len(roles)==1 and roles[0]['canLogin'] is True and not any(roles[0][k] for k in
         ('superuser','createRole','createDb','replication','bypassRls')),'ordinary-candidate-role')
    need(not any(x['member']==owner for x in c['memberships']), 'ordinary-candidate-memberships')
    universe={'roles':[r for r in c['roles'] if r['name']!=owner], 'memberships':c['memberships']}
    need(fingerprint(universe)==ROLE_UNIVERSE,'infra-role-semantics')
def verify(lines,c,ddl,owner,db):
    row=actual_ledger(lines)
    candidate_identity(c,owner,db)
    ledger=c['ledger']
    need(isinstance(ledger,list) and len(ledger)==1 and ledger[0]['name']==row['name'] and
         ledger[0]['checksum']==row['checksum'] and ledger[0]['startedAt']==row['started'] and
         ledger[0]['finishedAt']==row['finished'] and ledger[0]['rolledBackAt'] is None and
         ledger[0]['appliedSteps']==row['steps'],'catalog-ledger-stability')
    projection=catalog_projection(c,owner)
    bad=[k for k in FACETS if fingerprint(projection[k])!=FACETS[k]]
    if bad:
        return {'result':'semantic-difference','facets':bad}
    schema=schema_projection(ddl,owner)
    schema_fp=fingerprint(sorted((k[0],k[1],v) for k,v in schema.items()))
    if schema_fp!=SCHEMA_FINGERPRINT:
        return {'result':'semantic-difference','facets':['schema-clauses']}
    # The new privileged artifact separately records *actual* row counts for independent comparison.
    need(c['appTableCountRlsActive']==[],'candidate-count-visibility-unverified')
    observed=c['appTableRowCounts']
    want={'public.'+table:(3 if table=='AdipometryProtocol' else 0) for table in APP_TABLES}
    need(isinstance(observed,dict) and all(type(n) is int for n in observed.values()),'candidate-row-count-shape')
    if observed!=want: return {'result':'semantic-difference','facets':['candidate-row-counts']}
    return {'result':'ordinary-owner-fresh-and-noop-semantic-subset-match',
            'comparedReferenceRun':'51335020512','migrationSha256':MIGRATION_SHA,
            'catalogFingerprint':fingerprint(projection),'schemaFingerprint':schema_fp,
            'rowCountsFingerprint':fingerprint(observed),'appTables':len(observed),'globalRows':3,
            'actualLedgerRows':1,'limits':['no-upgrade-or-rollback','reference-census-separately-verified','not-H406']}
def main():
    from pathlib import Path
    if len(sys.argv)!=6: raise SystemExit(64)
    ledger,catalog,schema,owner,db=sys.argv[1:]
    try:
        report=verify(Path(ledger).read_text(encoding='utf-8').splitlines(),json.loads(Path(catalog).read_bytes()),
                      Path(schema).read_text(encoding='utf-8'),owner,db)
    except (ValueError,KeyError,TypeError,OSError):
        print('issue559_candidate_comparison={"result":"unavailable","reason":"evidence-not-admissible"}')
        raise SystemExit(69)
    print('issue559_candidate_comparison='+json.dumps(report,separators=(',',':')))
    if report['result']!='ordinary-owner-fresh-and-noop-semantic-subset-match':
        raise SystemExit(70)
if __name__=='__main__': main()
