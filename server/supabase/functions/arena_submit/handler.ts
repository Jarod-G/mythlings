// The arena_submit request (C5 §4 and §5), apart from its access to Supabase.
import { isOlder, isTeam } from "../submit_score/rules.ts";

export type Reply = { http: number; body: Record<string, unknown> };

export type Backend = {
	/** The player of an access token, null if it is missing or expired. */
	userId(token: string): Promise<string | null>;
	/** The `config` table, by key. */
	config(): Promise<Record<string, unknown>>;
	/** `arena_submit_apply`: repeat, expiry, rating. */
	apply(player: string, result: Record<string, unknown>): Promise<Reply>;
};

const MAX_BODY_CHARS = 16384;
const UUID = /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i;

function reply({ http, body }: Reply): Response {
	return new Response(JSON.stringify(body), {
		status: http,
		headers: { "Content-Type": "application/json" },
	});
}

function rejected(http: number, error: string, detail?: string): Reply {
	return { http, body: { status: "rejected", error, ...(detail ? { detail } : {}) } };
}

function isPlayerTeam(team: unknown): boolean {
	return isTeam(team) &&
		(team as { source?: unknown }[]).every((unit) => (unit.source ?? "monsters") === "monsters");
}

/** The name of the first missing or malformed field, null if the payload is well formed. */
export function invalidField(body: unknown): string | null {
	if (typeof body !== "object" || body === null || Array.isArray(body)) return "body";
	const value = body as Record<string, unknown>;
	const checks: Record<string, boolean> = {
		version: value.version === 1,
		game_version: typeof value.game_version === "string" &&
			/^\d{1,4}\.\d{1,4}\.\d{1,4}$/.test(value.game_version),
		fight_id: typeof value.fight_id === "string" && UUID.test(value.fight_id),
		won: typeof value.won === "boolean",
		team: isPlayerTeam(value.team),
		storyteller: value.storyteller === undefined || (typeof value.storyteller === "object" &&
			value.storyteller !== null && !Array.isArray(value.storyteller)),
		log_digest: typeof value.log_digest === "string" && /^[0-9a-f]{64}$/.test(value.log_digest),
	};
	return Object.keys(checks).find((field) => !checks[field]) ?? null;
}

async function parse(request: Request): Promise<unknown> {
	const text = await request.text();
	if (text.length > MAX_BODY_CHARS) return undefined;
	try {
		return JSON.parse(text);
	} catch {
		return undefined;
	}
}

export async function handle(request: Request, backend: Backend): Promise<Response> {
	try {
		const token = request.headers.get("Authorization")?.match(/^Bearer (.+)$/)?.[1];
		const player = token ? await backend.userId(token) : null;
		if (!player) return reply({ http: 401, body: { status: "error", error: "unauthorized" } });

		const body = request.method === "POST" ? await parse(request) : undefined;
		const field = invalidField(body);
		if (field) return reply(rejected(400, "invalid_payload", field));
		const result = body as Record<string, unknown>;

		const minimum = (await backend.config()).min_game_version as string | undefined;
		if (!minimum) throw new Error("config: missing min_game_version");
		if (isOlder(result.game_version as string, minimum)) {
			return reply(rejected(426, "outdated_version"));
		}
		return reply(await backend.apply(player, result));
	} catch (error) {
		console.error(error);
		return reply({ http: 500, body: { status: "error", error: "server_error" } });
	}
}
