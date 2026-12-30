"""Read-only PostgreSQL DDL projection and bounded anonymous diagnostics for issue #559."""
import collections, hashlib, json, re
from pathlib import Path

SCHEMA_FINGERPRINT='53157c3923f59906525668fa640c3e21323fa1279bf0e07eb2475dd08ddb5756'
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
def schema_clauses(ddl, owner):
    for name,kind,schema,record_owner,part in dump_records(ddl):
        need(schema=='public' and record_owner==owner,'unexpected dump object owner')
        for s in statements(part):
            if is_derived_ddl(s,name,owner):
                continue
            if kind=='TABLE':
                table,checks=detach(s)
                yield 'table', (schema,name), table
                for check in checks:
                    yield 'check', check_key(check), check.strip()
            elif kind=='CHECK CONSTRAINT':
                clause=re.sub(r'\n[ \t]+ADD CONSTRAINT ',' ADD CONSTRAINT ',s,count=1)
                yield 'check', check_key(clause), clause
            elif kind=='ACL':
                yield 'acl', (schema,name), normalize_explicit_acl(s,owner)
            else:
                yield kind, (schema,name), s

def is_derived_ddl(s,name,owner):
    if s.endswith(' OWNER TO '+owner+';'):
        need(s.startswith(('ALTER TYPE ','ALTER TABLE ','ALTER VIEW ','ALTER FUNCTION ')),'unknown owner DDL')
        return True
    if name in ('_prisma_migrations','_prisma_migrations _prisma_migrations_pkey'):
        need('_prisma_migrations' in s,'unknown prisma-ledger DDL')
        return True
    return s in ("SET default_tablespace = '';", 'SET default_table_access_method = heap;')

def normalize_explicit_acl(s,owner):
    need(s.startswith('REVOKE ALL ON FUNCTION public."createAdipometryDraft"(') and
         s.endswith((' FROM '+owner+';',' FROM PUBLIC;')),'unexpected explicit column/object grant or revoke')
    if s.endswith(' FROM '+owner+';'):
        return s[:-len(owner+';')]+'@dbOwner;'
    return s

def check_key(clause):
    # Metadata for diagnosis only. Do not reformat the actual gate's compared statement.
    m=re.match(r'^ALTER TABLE(?: ONLY)? (public\.'+IDENT+r')\s+ADD CONSTRAINT ('+IDENT+r')\s',clause)
    return (m[1],m[2]) if m else ('unparsed-check',fingerprint(clause))

def schema_projection(ddl,owner):
    return collections.Counter((kind,clause) for kind,_,clause in schema_clauses(ddl,owner))

def schema_inventory(ddl,owner):
    groups=collections.defaultdict(list)
    for kind,obj,clause in schema_clauses(ddl,owner):
        groups[kind,fingerprint(obj)].append(fingerprint(clause))
    return {kind+':'+ident:fingerprint(sorted(clauses)) for (kind,ident),clauses in groups.items()}

def compare_schema_inventory(ref,candidate,limit=24):
    difference=collections.Counter()
    samples=[]
    for key in sorted(ref.keys()|candidate.keys()):
        a,b=ref.get(key),candidate.get(key)
        if a==b:
            continue
        kind,sep,obj=key.rpartition(':')
        need(sep and re.fullmatch('[0-9a-f]{64}',obj) and re.fullmatch('[A-Za-z ]+',kind),'invalid opaque identity')
        case='missing' if b is None else 'extra' if a is None else 'changed'
        difference[kind,case]+=1
        if len(samples)<limit:
            samples.append(dict(kind=kind,case=case,objectKeySha256=obj,expectedSha256=a,actualSha256=b))
    return {'byCategory':{kind+' '+case:n for (kind,case),n in sorted(difference.items())},
            'sample':samples,'total':sum(difference.values())}

def fingerprint(value):
    return SHA(json.dumps(value,sort_keys=True,separators=(',',':'),ensure_ascii=False).encode())
def load_reference_inventory():
    payload=(Path(__file__).resolve().parent/'fixtures'/'issue-559'/'schema-reference-clause-fingerprints.json').read_bytes()
    need(SHA(payload)=='0f634c4c91d3fe88067b3a1e170cd93445a13b44db5624ebede5b1007c3fb737','diagnostic-reference-file')
    m=json.loads(payload)
    need(m['schemaVersion']==1 and m['kind']=='training-559-opaque-reference-object-diagnostics' and
         m['referenceSchemaGateSha256']==SCHEMA_FINGERPRINT and
         m['referenceInventorySha256']=='8796fb8c0c23d252b145557b720264864e90fb4217755ca0ded7dc5197ea0773',
         'diagnostic-reference-metadata')
    inv=m['objectFingerprints']
    need(len(inv)==1503 and fingerprint(inv)==m['referenceInventorySha256'],'diagnostic-reference-inventory')
    return inv

def schema_diagnostic(ddl,owner):
    try:
        ref=load_reference_inventory()
        out=compare_schema_inventory(ref,schema_inventory(ddl,owner))
        return {'status':'opaque-only',**out}
    except (ValueError,KeyError,TypeError,OSError):
        return {'status':'unavailable'}

