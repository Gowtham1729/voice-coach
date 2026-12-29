// One cached result per source. Herdr loads this module once for every open Fleet tab,
// so however many tabs exist, each source has one request at a time and one clock.
export function source(limit, first) {
  let last = 0, began = 0, turn = 0;
  return {
    value: first,
    busy(now) { return began > 0 && now - began < limit; },
    due(now, every) { return !this.busy(now) && now - last >= every; },
    // `replace` drops an answer still on its way, which may predate a change just made.
    async run(now, every, load, replace) {
      if (!replace && !this.due(now, every)) return false;
      last = began = now;
      const mine = ++turn;
      const finish = value => { if (mine === turn) { this.value = value; began = 0; } };
      try { finish(await load()); } catch { finish(this.value); }
      return true;
    }
  };
}
