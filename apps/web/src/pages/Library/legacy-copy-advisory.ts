type CatalogRow = {
  id: string;
  name: string;
  versionRootId?: string | null;
};

const unconfirmedSuffix = /\s*[(\[]\s*(?:nova versao|copia(?: \d+)?|versao \d+)\s*[)\]]\s*$/u;

function foldName(value: string): string {
  return value.normalize('NFKD').replace(/\p{M}+/gu, '').toLocaleLowerCase('pt-BR');
}

/** Advisory only. The caller supplies the loaded, tenant-scoped set. This
 * never establishes version lineage or changes, hides, or groups records. */
export function suspectedUnlinkedCopyIds(rows: readonly CatalogRow[]): Set<string> {
  const possible = new Set<string>();
  const buckets = new Map<string, CatalogRow[]>();
  for (const row of rows) {
    const folded = foldName(row.name);
    if (!row.versionRootId && unconfirmedSuffix.test(folded)) possible.add(row.id);
    const signature = folded.replace(unconfirmedSuffix, '')
      .replace(/[^\p{L}\p{N}]+/gu, ' ').trim();
    if (!signature) continue;
    const bucket = buckets.get(signature);
    if (bucket) bucket.push(row);
    else buckets.set(signature, [row]);
  }
  for (const bucket of buckets.values()) {
    if (new Set(bucket.map(row => row.versionRootId ?? row.id)).size < 2) continue;
    for (const row of bucket) if (!row.versionRootId) possible.add(row.id);
  }
  return possible;
}
