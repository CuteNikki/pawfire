// Loaded before Pawfire's server by run-accounts.ts: everything it would ask its database is answered from memory. Only the
// stores are replaced. Their rules are written again here, simpler, so this says nothing about Pawfire's SQL.
const ROOT = `${import.meta.dir}/../../../..`;
const source = `${ROOT}/apps/server/src`;
const { Accounts, hash } = await import(`${source}/accounts/accounts.ts`);
const { FriendStore } = await import(`${source}/friends/friend-store.ts`);
const { CampStore } = await import(`${source}/camps/camp-store.ts`);
const { ModerationStore } = await import(`${source}/moderation/moderation-store.ts`);
const { CampHistory } = await import(`${source}/camps/camp-history.ts`);
const { BenchmarkStore } = await import(`${source}/benchmarks/benchmark-store.ts`);
const { Doors } = await import(`${source}/moderation/kept-out.ts`);
const { parsePrivacy, newCode, isBan, STAFF_ACTIONS } = await import(`${ROOT}/packages/shared/src/index.ts`);

const newId = () => Bun.randomUUIDv7();
const accounts = new Map<string, any>();
const sessions = new Map<string, string>();
let friends: any[] = [],
  blocks: any[] = [],
  mutes: any[] = [],
  camps: any[] = [],
  measures: any[] = [],
  reports: any[] = [],
  keptOut: any[] = [];
let campModerators: any[] = [],
  campEvents: any[] = [],
  deeds: any[] = [];
const nameOf = (id: string) => accounts.get(id)?.save?.name || 'Someone';
const lookOf = (id: string) => accounts.get(id)?.save?.look ?? null;
const isPair = (one: any, a: string, b: string) => (one.by === a && one.to === b) || (one.by === b && one.to === a);

function connect(id: string, ids: { discordId?: string; steamId?: string }, name?: string) {
  const [[kind, value]] = Object.entries(ids) as [['discordId' | 'steamId', string]];
  const account = accounts.get(id);
  if ([...accounts.values()].some((one) => one !== account && one[kind] === value))
    return { result: 'taken', ids: null };
  if (account[kind] && account[kind] !== value) return { result: 'other', ids: null };
  Object.assign(account, ids, name ? { name } : {});
  return { result: 'done', ids: { discordId: account.discordId, steamId: account.steamId } };
}

Object.assign(Accounts.prototype, {
  async signIn({ id: discordId, name }: any) {
    let account = [...accounts.values()].find((one) => one.discordId === discordId);
    if (!account)
      accounts.set(
        (account = {
          id: newId(),
          revision: 0,
          save: null,
          discordId,
          steamId: null,
          privacy: {},
          isModerator: false,
          since: Date.now(),
        }).id,
        account,
      );
    account.name = name;
    const token = newId();
    sessions.set(token, account.id);
    return token;
  },
  async signInFromSteam(steamId: string) {
    let account = [...accounts.values()].find((one) => one.steamId === steamId);
    if (!account)
      accounts.set(
        (account = {
          id: newId(),
          revision: 0,
          save: null,
          discordId: null,
          steamId,
          privacy: {},
          isModerator: false,
          since: Date.now(),
        }).id,
        account,
      );
    const token = newId();
    sessions.set(token, account.id);
    return token;
  },
  async connectSteam(id: string, steamId: string) {
    return connect(id, { steamId });
  },
  async connectDiscord(id: string, { id: discordId, name }: any) {
    return connect(id, { discordId }, name);
  },
  async disconnect(id: string, place: 'discord' | 'steam') {
    const account = accounts.get(id);
    if (!account) return null;
    if (!account[`${place}Id`]) return 'done';
    if (!account.discordId || !account.steamId) return 'last';
    if (measures.some((one) => isOn(one) && (one.discordId === account.discordId || one.steamId === account.steamId)))
      return 'banned';
    Object.assign(account, place === 'discord' ? { discordId: null, name: null } : { steamId: null });
    return 'done';
  },
  async signInTo(id: string) {
    if (!accounts.has(id)) return null;
    const token = newId();
    sessions.set(token, id);
    return token;
  },
  async find(this: any, token: string) {
    const account = accounts.get(sessions.get(token) ?? '');
    if (!account) return null;
    const { id, revision, save, discordId, steamId, name, isModerator, privacy } = account;
    const role = this.developers.has(discordId) ? 'developer' : isModerator ? 'moderator' : null;
    return {
      id,
      revision,
      save,
      discordId,
      steamId,
      role,
      person: discordId && { name, picture: 'http://127.0.0.1/none.png' },
      privacy: parsePrivacy(privacy),
      renewed: false,
    };
  },
  async write(id: string, revision: number, save: any) {
    const account = accounts.get(id);
    if (!account) return null;
    const written = account.revision === revision;
    if (written) Object.assign(account, { save, revision: revision + 1 });
    return { written, account: { id, revision: account.revision, save: account.save } };
  },
  async signOut(token: string) {
    sessions.delete(token);
  },
  async ended(asked: string[]) {
    const on = new Set([...sessions].filter(([, account]) => accounts.has(account)).map(([token]) => hash(token)));
    return asked.filter((session) => !on.has(session));
  },
  async dataOf(id: string) {
    return accounts.has(id) ? { account: { id } } : null;
  },
  async remove(id: string) {
    accounts.delete(id);
    friends = friends.filter((one) => one.by !== id && one.to !== id);
    camps = camps.filter((one) => one.owner !== id);
  },
});

let benchmarks: { id: string; at: number; report: string }[] = [];
Object.assign(BenchmarkStore.prototype, {
  async clean() {},
  async add(report: string) {
    benchmarks.unshift({ id: newId(), at: Date.now(), report });
  },
  async list() {
    return benchmarks.map(({ id, at, report }) => ({ id, at, start: report.slice(0, 1500) }));
  },
  async read(id: string) {
    return benchmarks.find((one) => one.id === id)?.report ?? null;
  },
  async drop(id: string) {
    benchmarks = benchmarks.filter((one) => one.id !== id);
  },
});

Object.assign(FriendStore.prototype, {
  async of(account: string) {
    const tie = (id: string, other: string, kind: string) => ({
      id,
      account: other,
      name: nameOf(other),
      look: lookOf(other),
      kind,
    });
    return [
      ...friends
        .filter((one) => one.by === account)
        .map((one) => tie(one.id, one.to, one.state === 'friends' ? 'friend' : 'asked')),
      ...friends
        .filter((one) => one.to === account && one.state !== 'declined')
        .map((one) => tie(one.id, one.by, one.state === 'friends' ? 'friend' : 'asking')),
      ...blocks.filter((one) => one.account === account).map((one) => tie(one.id, one.blocked, 'blocked')),
    ];
  },
  async ask(this: any, from: string, to: string, { unwanted = false, closed = false } = {}) {
    if (await this.isBlocked(from, to)) return { result: 'blocked', heard: false };
    const there = friends.find((one) => isPair(one, from, to));
    if (there?.by === to && there.state !== 'friends') {
      there.state = 'friends';
      return { result: 'friends', heard: true };
    }
    if (closed) return { result: 'closed', heard: false };
    if (there) return { result: 'already', heard: false };
    const state = unwanted || (await this.isBlocked(to, from)) ? 'declined' : 'asked';
    friends.push({ id: newId(), by: from, to, state });
    return { result: 'asked', heard: state === 'asked' };
  },
  async accept(account: string, id: string) {
    const one = friends.find((one) => one.id === id && one.to === account && one.state === 'asked');
    if (one) one.state = 'friends';
    return one?.by ?? null;
  },
  async drop(account: string, id: string) {
    const one = friends.find((one) => one.id === id && (one.by === account || one.to === account));
    if (one?.to === account && one.state === 'asked') one.state = 'declined';
    else friends = friends.filter((other) => other !== one);
    return !one || one.state === 'declined' ? null : one.by === account ? one.to : one.by;
  },
  async isBlocked(account: string, blocked: string) {
    return blocks.some((one) => one.account === account && one.blocked === blocked);
  },
  async blockersOf(account: string) {
    return blocks.filter((one) => one.blocked === account).map((one) => one.account);
  },
  async block(this: any, account: string, blocked: string) {
    if (!(await this.isBlocked(account, blocked))) blocks.push({ id: newId(), account, blocked });
    friends = friends.filter((one) => !isPair(one, account, blocked));
  },
  async unblock(account: string, id: string) {
    const one = blocks.find((one) => one.id === id && one.account === account);
    blocks = blocks.filter((other) => other !== one);
    return one?.blocked ?? null;
  },
  async mutedBy(account: string) {
    return mutes.filter((one) => one.account === account).map((one) => one.muted);
  },
  async setMuted(account: string, muted: string, on: boolean) {
    mutes = mutes.filter((one) => one.account !== account || one.muted !== muted);
    if (on) mutes.push({ account, muted });
  },
  async privacyOf(account: string) {
    return parsePrivacy(accounts.get(account)?.privacy);
  },
  async changePrivacy(account: string, changes: any) {
    return parsePrivacy(Object.assign(accounts.get(account).privacy, changes));
  },
  async nameOf(account: string) {
    return nameOf(account);
  },
});

const withTeam = (camp: any) =>
  camp
    ? { ...camp, campModerators: campModerators.filter((one) => one.camp === camp.id).map((one) => one.account) }
    : null;
Object.assign(CampStore.prototype, {
  async everyones() {
    return null;
  },
  async saveEveryones() {},
  async byCode(code: string) {
    return withTeam(camps.find((one) => one.about.code === code));
  },
  async byOwner(account: string) {
    return withTeam(camps.find((one) => one.owner === account));
  },
  async campModerators(camp: string) {
    return campModerators
      .filter((one) => one.camp === camp && accounts.has(one.account))
      .map(({ id, account }) => ({ id, account, name: nameOf(account), look: lookOf(account) }));
  },
  async addCampModerator(this: any, camp: string, account: string, most: number) {
    const there = campModerators.filter((one) => one.camp === camp);
    if (there.some((one) => one.account === account)) return 'there';
    if (there.length >= most) return 'full';
    campModerators.push({ id: newId(), camp, account });
    return 'added';
  },
  async removeCampModerator(camp: string, account: string) {
    const before = campModerators.length;
    campModerators = campModerators.filter((one) => one.camp !== camp || one.account !== account);
    return campModerators.length < before;
  },
  async create(this: any, owner: string, details: any, sky: any) {
    if (await this.byOwner(owner)) return null;
    const camp = { id: newId(), owner, about: { ...details, code: newCode() }, sky, campModerators: [] };
    camps.push(camp);
    return camp;
  },
  async save(id: string, about: any, sky: any) {
    const camp = camps.find((one) => one.id === id);
    if (camp) Object.assign(camp, { about: { ...about, code: camp.about.code }, sky });
  },
  async recode(id: string) {
    const camp = camps.find((one) => one.id === id);
    if (camp) camp.about = { ...camp.about, code: newCode() };
    return camp?.about.code ?? null;
  },
});

Object.assign(CampHistory.prototype, {
  async add(camp: string, { action, by, about, edits = [] }: any) {
    const last = campEvents[0];
    const isGoingOn = action === 'edit' && last?.camp === camp && last.action === 'edit' && last.account === by;
    if (isGoingOn) last.edits = [...last.edits, ...edits];
    else campEvents.unshift({ id: newId(), camp, at: Date.now(), action, account: by, about, edits });
  },
  async list(camp: string, before: string | null) {
    const found = campEvents
      .filter((one) => one.camp === camp && (!before || one.id < before))
      .map(({ id, at, action, account, about, edits }) => ({
        id,
        at,
        action,
        edits,
        by: { name: nameOf(account), look: lookOf(account) },
        whom: about
          ? about.account
            ? { name: nameOf(about.account), look: lookOf(about.account), isGuest: false }
            : { name: about.name, look: about.look, isGuest: true }
          : null,
      }));
    return { events: found.slice(0, 50), more: found.length > 50 };
  },
  async clean() {},
});

const isOn = (one: any) => isBan(one.measure) && !one.liftedBy && (!one.until || one.until > new Date());
const open = () => reports.filter((one) => !one.isHandled);
Object.assign(ModerationStore.prototype, {
  async idsOf(account: string) {
    return { discordId: accounts.get(account)?.discordId ?? null, steamId: accounts.get(account)?.steamId ?? null };
  },
  async clean() {},
  async bans() {
    return measures.filter(isOn);
  },
  async add(taken: any) {
    measures.unshift({ ...taken, liftedBy: null });
    return { discordId: taken.discordId, steamId: taken.steamId };
  },
  async lift(id: string, by: string) {
    for (const one of measures) if (one.id === id) one.liftedBy ??= ((one.liftedAt = Date.now()), by);
  },
  async measures() {
    return measures.map((one) => {
      const { id, measure, name, look, reason, note, by, at, until, discordId, steamId, liftedBy, tried = null } = one;
      return {
        id,
        measure,
        name,
        look,
        reason,
        note,
        by,
        at: at.getTime(),
        until: until?.getTime() ?? null,
        isGuest: !discordId && !steamId,
        liftedBy,
        isOn: isOn(one),
        tried,
      };
    });
  },
  async addReport(whom: any, { reason, note }: any, by: string, camp: string, lines: string[]) {
    const id = newId();
    reports.push({ id, whom, reason, note, by, camp, lines, at: Date.now() });
    return id;
  },
  async addSound() {},
  async soundOf() {
    return null;
  },
  async countReports() {
    return open().length;
  },
  async reports() {
    return open().map(({ whom, ...one }) => ({
      ...one,
      name: whom.name,
      look: whom.look,
      isGuest: !whom.discordId && !whom.steamId,
      whom,
      before: 0,
      sound: null,
    }));
  },
  async reported(id: string) {
    return open().find((one) => one.id === id) ?? null;
  },
  async handle(id: string, by: string) {
    for (const one of reports)
      if (one.id === id) Object.assign(one, { isHandled: true, handledBy: by, handledAt: Date.now() });
  },
  async addDeed({ action, by, whom = null, note = '', camp = null, edits = [] }: any) {
    deeds.push({
      id: newId(),
      at: Date.now(),
      action,
      by: by.name,
      whom: whom && { ...whom, isGuest: false },
      note,
      camp,
      edits,
    });
  },
  async history(kind: keyof typeof STAFF_ACTIONS | null, search: string) {
    const nothing = { measure: null, until: null, whom: null, reason: null, note: '', camp: null, edits: [] };
    const whom = ({ name, look, discordId, steamId }: any) => ({ name, look, isGuest: !discordId && !steamId });
    const about = (one: any) => ({
      ...nothing,
      measure: one.measure,
      until: one.until?.getTime() ?? null,
      whom: whom(one),
      reason: one.reason,
      note: one.note,
    });
    const all = [
      ...measures.map((one) => ({ ...about(one), id: one.id, at: one.at.getTime(), action: 'measure', by: one.by })),
      ...measures
        .filter((one) => one.liftedAt)
        .map((one) => ({ ...about(one), id: `${one.id}-lift`, at: one.liftedAt, action: 'lift', by: one.liftedBy })),
      ...reports
        .filter((one) => one.isHandled)
        .map((one) => ({
          ...nothing,
          id: one.id,
          at: one.handledAt,
          action: 'report',
          by: one.handledBy,
          whom: whom(one.whom),
          reason: one.reason,
          note: one.note,
          camp: one.camp,
        })),
      ...deeds.map((one) => ({ ...nothing, ...one })),
    ];
    const actions: readonly string[] | null = kind && STAFF_ACTIONS[kind];
    const named = (name = '') => name.toLowerCase().includes(search.toLowerCase());
    return {
      events: all
        .filter((one) => (!actions || actions.includes(one.action)) && (named(one.by) || named(one.whom?.name)))
        .sort((a, b) => b.at - a.at)
        .slice(0, 50),
      next: null,
    };
  },
  async sinceWhen(ids: string[]) {
    return new Map(ids.map((id) => [id, accounts.get(id)?.since]));
  },
  async whoIs(id: string) {
    return { name: nameOf(id), look: lookOf(id) };
  },
  async isGameModerator({ discordId, steamId }: any) {
    return [...accounts.values()].some(
      (one) => ((discordId && one.discordId === discordId) || (steamId && one.steamId === steamId)) && one.isModerator,
    );
  },
  async gameModerators() {
    return [...accounts.values()]
      .filter((one) => one.isModerator)
      .map(({ id }) => ({ id, name: nameOf(id), look: lookOf(id) }));
  },
  async setGameModerator(id: string, on: boolean) {
    const account = accounts.get(id);
    const changes = !!account.isModerator !== on;
    account.isModerator = on;
    return changes;
  },
  async nameOf(id: string) {
    return nameOf(id);
  },
});

// The doors ask by themselves, with four questions about one table
const sql = async (parts: TemplateStringsArray, ...values: string[]) => {
  const question = parts.join('?');
  const [first, second] = values;
  if (question.includes('INSERT INTO kept_out')) keptOut.push({ id: newId(), owner: first, account: second });
  else if (question.includes('SELECT 1 FROM kept_out'))
    return keptOut.filter((one) => one.owner === first && one.account === second);
  else if (question.includes('DELETE FROM kept_out')) {
    const gone = keptOut.filter((one) => one.id === first && one.owner === second);
    keptOut = keptOut.filter((one) => !gone.includes(one));
    return gone;
  } else if (question.includes('FROM kept_out JOIN'))
    return keptOut
      .filter((one) => one.owner === first)
      .map(({ id, account }) => ({ id, name: nameOf(account), look: lookOf(account) }));
  else throw new Error(`Nothing here knows ${question}`);
  return [];
};
for (const name of ['isShut', 'sendOut', 'list', 'letIn']) {
  const usual = Doors.prototype[name];
  Doors.prototype[name] = function (this: any, ...given: any[]) {
    this.database = { get: async () => sql };
    return usual.apply(this, given);
  };
}
