// Edge Function: the only writer of `scores`. Its service role key stays on the server.
import { type Backend, handle, type Reply } from "./handler.ts";

declare const Deno: {
	env: { get(name: string): string | undefined };
	serve(handler: (request: Request) => Promise<Response>): void;
};

const url = Deno.env.get("SUPABASE_URL")!;
const key = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

async function call(path: string, init: RequestInit = {}): Promise<unknown> {
	const response = await fetch(url + path, {
		...init,
		headers: { apikey: key, Authorization: `Bearer ${key}`, "Content-Type": "application/json" },
	});
	if (!response.ok) throw new Error(`${path}: ${response.status} ${await response.text()}`);
	return await response.json();
}

const backend: Backend = {
	async userId(token) {
		const response = await fetch(`${url}/auth/v1/user`, {
			headers: { apikey: key, Authorization: `Bearer ${token}` },
		});
		if (response.status >= 500) throw new Error(`auth: ${response.status}`);
		const user = await response.json();
		return response.ok ? user.id ?? null : null;
	},
	async config() {
		const rows = await call("/rest/v1/config?select=key,value") as { key: string; value: unknown }[];
		return Object.fromEntries(rows.map((row) => [row.key, row.value]));
	},
	async apply(player, submission, rejection) {
		return await call("/rest/v1/rpc/submit_score_apply", {
			method: "POST",
			body: JSON.stringify({
				p_player: player,
				p_submission: submission,
				p_rejection: rejection,
			}),
		}) as Reply;
	},
};

Deno.serve((request) => handle(request, backend));
