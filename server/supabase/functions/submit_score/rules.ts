// What a submission must look like (C4 §4) and the V1 plausibility check (E6-2).

export type Unit = { monster_id: string; level: number; row: number; col: number };

export type Submission = {
	version: number;
	submission_id: string;
	game_version: string;
	played_at: string;
	mode: "well" | "echo" | "titan_free" | "titan_balanced";
	period: string;
	score: number;
	team: Unit[];
	team_power: number;
	attempts: number;
	seed: number;
};

/** The `plausibility` row of the `config` table. */
export type Limits = {
	level_max: number;
	unit_power: { min_base: number; min_per_level: number; max_base: number; max_per_level: number };
	damage_per_power: number;
	well_floor_max: number;
	attempts_max: Record<string, number>;
};

const TEAM_SIZE = 5;
const ROWS = 2;
const COLS = 3;
const STARS_MAX = 5;
const INT_MAX = 2147483647;
const PERIODS: Record<string, RegExp> = {
	well: /^all$/,
	echo: /^\d{4}-\d{2}-\d{2}$/,
	titan_free: /^\d{4}-W\d{2}$/,
	titan_balanced: /^\d{4}-W\d{2}$/,
};
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
const VERSION = /^\d{1,4}\.\d{1,4}\.\d{1,4}$/;

function isInt(value: unknown, min: number, max: number): value is number {
	return Number.isSafeInteger(value) && (value as number) >= min && (value as number) <= max;
}

function matches(value: unknown, pattern: RegExp): value is string {
	return typeof value === "string" && pattern.test(value);
}

function isObject(value: unknown): value is Record<string, unknown> {
	return typeof value === "object" && value !== null && !Array.isArray(value);
}

export function isTeam(team: unknown): boolean {
	if (!Array.isArray(team) || team.length !== TEAM_SIZE) return false;
	const ids = new Set<string>();
	const cells = new Set<string>();
	for (const unit of team) {
		if (!isObject(unit) || !matches(unit.monster_id, /^[a-z0-9_]{1,64}$/)) return false;
		if (!isInt(unit.level, 1, INT_MAX)) return false;
		if (!isInt(unit.row, 0, ROWS - 1) || !isInt(unit.col, 0, COLS - 1)) return false;
		if (unit.stars !== undefined && !isInt(unit.stars, 0, STARS_MAX)) return false;
		ids.add(unit.monster_id);
		cells.add(`${unit.row},${unit.col}`);
	}
	return ids.size === TEAM_SIZE && cells.size === TEAM_SIZE;
}

/** The name of the first missing or malformed field, null if the payload is well formed. */
export function invalidField(body: unknown): string | null {
	if (!isObject(body)) return "body";
	const checks: Record<string, boolean> = {
		version: body.version === 1,
		submission_id: matches(body.submission_id, UUID),
		game_version: matches(body.game_version, VERSION),
		played_at: typeof body.played_at === "string" && !Number.isNaN(Date.parse(body.played_at)),
		mode: typeof body.mode === "string" && Object.hasOwn(PERIODS, body.mode),
		score: isInt(body.score, 0, Number.MAX_SAFE_INTEGER),
		team: isTeam(body.team),
		team_power: isInt(body.team_power, 0, INT_MAX),
		attempts: isInt(body.attempts, 1, INT_MAX),
		seed: isInt(body.seed, Number.MIN_SAFE_INTEGER, Number.MAX_SAFE_INTEGER),
	};
	for (const [field, ok] of Object.entries(checks)) {
		if (!ok) return field;
	}
	return matches(body.period, PERIODS[body.mode as string]) ? null : "period";
}

export function isOlder(version: string, minimum: string): boolean {
	const a = version.split(".").map(Number);
	const b = minimum.split(".").map(Number);
	for (let i = 0; i < 3; i++) {
		if (a[i] !== b[i]) return a[i] < b[i];
	}
	return false;
}

/** The id of the first rule the submission breaks, null if it is plausible. */
export function brokenRule(submission: Submission, limits: Limits): string | null {
	const { team, team_power, score, mode, attempts } = submission;
	if (team.some((unit) => unit.level > limits.level_max)) return "level_above_max";
	const power = limits.unit_power;
	let min = 0;
	let max = 0;
	for (const unit of team) {
		min += power.min_base + power.min_per_level * (unit.level - 1);
		max += power.max_base + power.max_per_level * (unit.level - 1);
	}
	if (team_power < min || team_power > max) return "power_out_of_range";
	if (attempts > (limits.attempts_max[mode] ?? INT_MAX)) return "attempts_above_max";
	// The Well keeps a floor; the bosses keep the damage of one fight of at most 60 s.
	const ceiling = mode === "well" ? limits.well_floor_max : team_power * limits.damage_per_power;
	return score > ceiling ? "score_above_ceiling" : null;
}
