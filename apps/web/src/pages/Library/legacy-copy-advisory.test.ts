import { describe, expect, it } from 'vitest';
import { suspectedUnlinkedCopyIds } from './legacy-copy-advisory';

describe('#582 review hints are not proof of version identity', () => {
  it('flags explicit duplicate markers even when the source is not in the loaded result', () => {
    expect(suspectedUnlinkedCopyIds([
      { id: 'old', name: 'Flexão (nova versão)' }, { id: 'manual', name: 'Ponte [Cópia 2]' },
    ])).toEqual(new Set(['old', 'manual']));
  });
  it('flags independent identities that differ only by punctuation, case or accents', () => {
    expect(suspectedUnlinkedCopyIds([
      { id: 'a', name: 'Mobilidade de Quadril – Ilíopsoas' },
      { id: 'b', name: '  MOBILIDADE de quadril: iliopsoas ' },
      { id: 'c', name: 'Mobilidade de Ombro' },
    ])).toEqual(new Set(['a', 'b']));
  });
  it('does not treat an explicitly linked family as an ambiguous copy', () => {
    expect(suspectedUnlinkedCopyIds([
      { id: 'a', name: 'Flexão' }, { id: 'b', name: 'Flexão', versionRootId: 'a' },
    ])).toEqual(new Set());
  });
  it('does not infer a relation from an edit or common word', () => {
    expect(suspectedUnlinkedCopyIds([
      { id: 'a', name: 'Flexão de quadril' }, { id: 'b', name: 'Flexão de ombro' },
      { id: 'c', name: 'Ponte dinâmica' },
    ])).toEqual(new Set());
  });
  it('does not mutate, infer, or combine rows', () => {
    const rows = Object.freeze([{ id: 'a', name: 'Flexão' }, { id: 'b', name: 'Flexão (cópia)' }].map(row => Object.freeze(row)));
    expect(suspectedUnlinkedCopyIds(rows)).toEqual(new Set(['a', 'b']));
    expect(rows).toEqual([{ id: 'a', name: 'Flexão' }, { id: 'b', name: 'Flexão (cópia)' }]);
  });
});
