// One cached result per source. Herdr loads this module once for every open Fleet tab,
// so however many tabs exist, each source is asked at most once per interval.
export function source(every, limit, first) {
  let last = 0, began = 0;
  return {
    value: first,
    busy(now) { return began > 0 && now - began < limit; },
    due(now) { return now - last >= every; },
    // `force` skips the interval, never a request that is still running.
    async run(now, load, force) {
      if (this.busy(now) || (!force && !this.due(now))) return false;
      last = began = now;
      const mine = value => { if (began === now) { this.value = value; began = 0; } };
      try { mine(await load()); } catch { mine(this.value); }
      return true;
    }
  };
}
