import assert from "node:assert/strict";
import { test } from "node:test";
import { existsSync, readFileSync } from "node:fs";
import { type Backend, handle } from "./handler.ts";

const ids = ["ember_fox", "granite_ram", "lantern_wisp", "tide_sprite", "storm_hare"];

function example(changes: Record<string, unknown> = {}) {
	return {
		version: 1,
		game_version: "0.3.0",
		fight_id: "0f8b5c4e-3a0e-4d0b-9a57-6a3f5f3f6c21",
		won: true,
		team: ids.map((monster_id, i) => ({ monster_id, level: 24, row: i % 2, col: i % 3 })),
		log_digest: "a".repeat(64),
		...changes,
	};
}

async function send(body: unknown, token = "token") {
	const applied: unknown[] = [];
	const backend: Backend = {
		userId: async (value) => value === "token" ? "player" : null,
		config: async () => ({ min_game_version: "0.2.0" }),
		apply: async (_player, result) => {
			applied.push(result);
			return { http: 200, body: { status: "ok" } };
		},
	};
	const response = await handle(new Request("http://local/arena_submit", {
		method: "POST",
		headers: token ? { Authorization: `Bearer ${token}` } : {},
		body: JSON.stringify(body),
	}), backend);
	return { http: response.status, body: await response.json(), applied };
}

test("a well formed result is applied", async () => {
	const { http, body, applied } = await send(example());
	assert.equal(http, 200);
	assert.deepEqual(body, { status: "ok" });
	assert.deepEqual(applied, [example()]);
});

test("a missing token, a malformed field and an old game are refused", async () => {
	const team = example().team;
	const cases: [number, string | undefined, unknown, string][] = [
		[401, undefined, example(), ""],
		[400, "fight_id", example({ fight_id: "1" }), "token"],
		[400, "won", example({ won: 1 }), "token"],
		[400, "team", example({ team: team.slice(1) }), "token"],
		[400, "team", example({ team: team.map((unit) => ({ ...unit, source: "enemies" })) }), "token"],
		[400, "storyteller", example({ storyteller: [] }), "token"],
		[400, "log_digest", example({ log_digest: "abc" }), "token"],
		[426, undefined, example({ game_version: "0.1.9" }), "token"],
	];
	for (const [status, field, body, token] of cases) {
		const reply = await send(body, token);
		assert.equal(reply.http, status, field);
		assert.equal(reply.body.detail, field);
		assert.equal(reply.applied.length, 0);
	}
});

// The grades file of the game's data; skipped until it exists.
const csv = new URL("../../../../data/arena_grades.csv", import.meta.url);

test("the server holds the grades of the game", { skip: !existsSync(csv) }, () => {
	const migration = readFileSync(
		new URL("../../migrations/20261211180000_arena.sql", import.meta.url), "utf8");
	const server = JSON.parse(migration.match(/\('arena_grades', '(\[[\s\S]*?\])'\)/)![1]);
	const [header, ...lines] = readFileSync(csv, "utf8").trim().split(/\r?\n/);
	const columns = header.split(",");
	const game = lines.map((line) => {
		const cells = line.split(",");
		const cell = (name: string) => cells[columns.indexOf(name)];
		return {
			id: cell("id"),
			min_rating: Number(cell("min_rating")),
			reset_rating: Number(cell("reset_rating")),
		};
	});
	assert.deepEqual(server, game);
});
