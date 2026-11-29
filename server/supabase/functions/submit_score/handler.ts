// The submit_score request (C4 §4 and §5), apart from its access to Supabase.
import { brokenRule, invalidField, isOlder, type Limits, type Submission } from "./rules.ts";

export type Reply = { http: number; body: Record<string, unknown> };

export type Backend = {
	/** The player of an access token, null if it is missing or expired. */
	userId(token: string): Promise<string | null>;
	/** The `config` table, by key. */
	config(): Promise<Record<string, unknown>>;
	/** `submit_score_apply`: rate limit, repeat, period, storage. */
	apply(player: string, submission: Submission, rejection: Reply | null): Promise<Reply>;
};

const MAX_BODY_CHARS = 16384;

function reply({ http, body }: Reply): Response {
	return new Response(JSON.stringify(body), {
		status: http,
		headers: { "Content-Type": "application/json" },
	});
}

function rejected(http: number, error: string, detail?: string): Reply {
	return { http, body: { status: "rejected", error, ...(detail ? { detail } : {}) } };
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
		const submission = body as Submission;

		const config = await backend.config();
		const minimum = config.min_game_version as string | undefined;
		const limits = config.plausibility as Limits | undefined;
		if (!minimum || !limits) throw new Error("config: missing min_game_version or plausibility");

		let rejection: Reply | null = null;
		if (isOlder(submission.game_version, minimum)) {
			rejection = rejected(426, "outdated_version");
		} else {
			const rule = brokenRule(submission, limits);
			if (rule) rejection = rejected(422, "implausible", rule);
		}
		return reply(await backend.apply(player, submission, rejection));
	} catch (error) {
		console.error(error);
		return reply({ http: 500, body: { status: "error", error: "server_error" } });
	}
}
