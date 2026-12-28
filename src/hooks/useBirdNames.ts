import { useQuery } from '@tanstack/react-query';
import { fetchBirdNames, isEBirdCode } from '../api/ebird';
import type { SightingRow } from '../types/database';

/**
 * Some sightings were saved with only a species code ("amecro") because the
 * local bird list hadn't loaded yet. This looks up the missing names.
 * Returns a function that gives the best name for a sighting.
 */
export function useBirdNames(sightings: SightingRow[]): (s: SightingRow) => string {
  const missing = [
    ...new Set(sightings.filter((s) => !s.common_name).map((s) => s.species_code)),
  ].filter(isEBirdCode).sort();

  const { data: names = {}, isLoading } = useQuery({
    queryKey: ['bird-names', missing],
    queryFn: () => fetchBirdNames(missing),
    enabled: missing.length > 0,
    staleTime: Infinity,
  });

  return (s) => {
    if (s.common_name) return s.common_name;
    if (names[s.species_code]) return names[s.species_code].comName;
    if (s.scientific_name) return s.scientific_name;
    // Birds logged from Identify that aren't on the local list are saved as
    // "identify-pelecanus-occidentalis" → "Pelecanus occidentalis"
    if (s.species_code.startsWith('identify-')) {
      const sci = s.species_code.slice('identify-'.length).replace(/-/g, ' ');
      return sci.charAt(0).toUpperCase() + sci.slice(1);
    }
    return isLoading ? '…' : s.species_code;
  };
}
