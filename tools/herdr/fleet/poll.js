// One cached result per source. Herdr loads this module once for every open Fleet tab,
// so however many tabs exist, each source has one request at a time and one clock.
export function source(limit, first) {
  let last = 0, began = 0;
  return {
    value: first,
    busy(now) { return began > 0 && now - began < limit; },
    due(now, every) { return !this.busy(now) && now - last >= every; },
    async run(now, every, load) {
      if (!this.due(now, every)) return false;
      last = began = now;
      const mine = value => { if (began === now) { this.value = value; began = 0; } };
      try { mine(await load()); } catch { mine(this.value); }
      return true;
    }
  };
}
