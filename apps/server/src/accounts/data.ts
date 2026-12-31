import type { SQL } from 'bun';

import { parsePrivacy, parseSave } from '@pawfire/shared';

import { pictureOf } from './discord';

type Row = Record<string, unknown>;
interface Friend {
  name: string | null;
  asked_by_them: boolean;
  state: 'asked' | 'friends' | 'declined' | 'dropped';
  since: Date;
}

/** What a friendship is called for whoever wants to know. Someone who asked isn't told that it was declined. */
function stateOf({ asked_by_them: byThem, state }: Friend) {
  if (state === 'friends') return 'friends';
  if (state === 'dropped') return byThem ? null : 'asked by you, and taken back';
  if (!byThem) return 'asked by you';
  return state === 'declined' ? 'declined by you' : 'asked you';
}

/**
 * Everything that's stored about whoever has an account, for them to read or take elsewhere. Where it's about someone else as well, only
 * what they can see in the game is in it.
 */
export async function dataOf(sql: SQL, id: string) {
  const [account]: Row[] = await sql`
    SELECT discord_id, steam_id, discord_name, discord_avatar, is_moderator, revision, save, privacy, created_at, saved_at
    FROM accounts WHERE id = ${id}`;
  if (!account) return null;
  const discordId = account['discord_id'] as string | null;
  const steamId = account['steam_id'] as string | null;
  const avatar = account['discord_avatar'] as string | null;
  const [
    sessions,
    camps,
    friends,
    blocked,
    muted,
    keptOut,
    measures,
    reports,
    campModerators,
    moderates,
    happened,
    did,
  ]: [Row[], Row[], Friend[], Row[], Row[], Row[], Row[], { count: number }[], Row[], Row[], Row[], Row[]] =
    await Promise.all([
      sql`SELECT expires_at AS "endsAt" FROM sessions WHERE account_id = ${id} ORDER BY expires_at`,
      sql`
      SELECT name, code, is_public AS "isPublic", accounts_only AS "accountsOnly", voice, size, island, seed::text, tags, sky,
        created_at AS "madeAt", saved_at AS "savedAt"
      FROM camps WHERE owner_id = ${id}`,
      sql`
      SELECT other.save->>'name' AS name, friends.asked = ${id} AS asked_by_them, state, friends.created_at AS since
      FROM friends JOIN accounts other ON other.id = CASE WHEN asked_by = ${id} THEN asked ELSE asked_by END
      WHERE asked_by = ${id} OR asked = ${id} ORDER BY friends.created_at`,
      sql`
      SELECT other.save->>'name' AS name, blocks.created_at AS since
      FROM blocks JOIN accounts other ON other.id = blocked WHERE account = ${id} ORDER BY blocks.created_at`,
      sql`
      SELECT other.save->>'name' AS name, mutes.created_at AS since
      FROM mutes JOIN accounts other ON other.id = muted WHERE account = ${id} ORDER BY mutes.created_at`,
      sql`
      SELECT other.save->>'name' AS name, kept_out.created_at AS since
      FROM kept_out JOIN accounts other ON other.id = account WHERE owner = ${id} ORDER BY kept_out.created_at`,
      sql`
      SELECT measure, name, look, reason, note, tried AS "triedToWrite", created_at AS "takenAt", until, lifted_at AS "liftedAt"
      FROM measures WHERE discord_id = ${discordId} OR steam_id = ${steamId} ORDER BY created_at`,
      sql`SELECT count(*)::int AS count FROM reports WHERE discord_id = ${discordId} OR steam_id = ${steamId}`,
      sql`
      SELECT other.save->>'name' AS name, camp_moderators.created_at AS since
      FROM camp_moderators JOIN camps ON camps.id = camp JOIN accounts other ON other.id = account
      WHERE owner_id = ${id} ORDER BY camp_moderators.created_at`,
      sql`
      SELECT camps.name AS camp, camp_moderators.created_at AS since
      FROM camp_moderators JOIN camps ON camps.id = camp WHERE account = ${id} ORDER BY camp_moderators.created_at`,
      // Someone who was only sent out or kept out somewhere isn't told by whom, as in the game
      sql`
      SELECT camps.name AS camp, action, edits, camp_history.created_at AS at,
        CASE WHEN owner_id = ${id} OR by_account = ${id} THEN coalesce(them.save->>'name', 'Someone') END AS by,
        CASE WHEN action NOT IN ('edit', 'new-code') THEN coalesce(guest_name, whom.save->>'name', 'Someone') END AS about
      FROM camp_history JOIN camps ON camps.id = camp
      LEFT JOIN accounts them ON them.id = by_account
      LEFT JOIN accounts whom ON whom.id = account
      WHERE owner_id = ${id} OR by_account = ${id} OR account = ${id} ORDER BY camp_history.id`,
      sql`
      SELECT action, name AS about, note, camp, edits, created_at AS at
      FROM staff_actions WHERE by_account = ${id} ORDER BY created_at`,
    ]);
  return {
    account: {
      id,
      isGameModerator: account['is_moderator'],
      madeAt: account['created_at'],
      savedAt: account['saved_at'],
      timesSaved: account['revision'],
    },
    discord: discordId && {
      id: discordId,
      name: account['discord_name'],
      picture: avatar && pictureOf({ id: discordId, avatar }),
    },
    steam: steamId && { id: steamId },
    signedIn: sessions,
    /** Their name in the game, their characters and what they caught. */
    player: parseSave(account['save']),
    privacy: parsePrivacy(account['privacy']),
    camp: camps[0] ?? null,
    friends: friends.flatMap((one) => {
      const state = stateOf(one);
      return state ? [{ name: one.name, state, since: one.since }] : [];
    }),
    blocked,
    muted,
    keptOutOfYourCamp: keptOut,
    campModeratorsOfYourCamp: campModerators,
    campModeratorOf: moderates,
    /** At their own camp, and what they did or what was done about them at others. */
    campHistory: happened,
    /** What they did to look after the game. */
    asGameModerator: did,
    warningsAndBans: measures,
    reports: {
      count: reports[0]?.count ?? 0,
      about:
        "What's in reports about you could tell who sent them, so it's not in here. The privacy policy says how to ask about them.",
    },
  };
}
