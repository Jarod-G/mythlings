import assert from "node:assert/strict";
import { test } from "node:test";
import { readFileSync } from "node:fs";
import { type Backend, handle, type Reply } from "./handler.ts";
import type { Submission } from "./rules.ts";

const migration = readFileSync(
	new URL("../../migrations/20261129220000_scores.sql", import.meta.url), "utf8");
const limits = JSON.parse(migration.match(/\('plausibility', '(\{[\s\S]*?\})'\)/)![1]);

function example(changes: Partial<Submission> = {}): Submission {
	const ids = ["ember_fox", "granite_ram", "lantern_wisp", "tide_sprite", "storm_hare"];
	return {
		version: 1,
		submission_id: "0f8b5c4e-3a0e-4d0b-9a57-6a3f5f3f6c21",
		game_version: "0.3.0",
		played_at: "2026-11-28T19:42:10Z",
		mode: "titan_free",
		period: "2026-W48",
		score: 18240,
		team: ids.map((monster_id, i) => ({ monster_id, level: 24, row: i % 2, col: i % 3 })),
		team_power: 11000,
		attempts: 2,
		seed: 20261128,
		...changes,
	};
}

async function send(body: unknown, overrides: Partial<Backend> = {}, token = "token") {
	const applied: (Reply | null)[] = [];
	const backend: Backend = {
		userId: async (value) => value === "token" ? "player" : null,
		config: async () => ({ min_game_version: "0.2.0", plausibility: limits }),
		apply: async (_player, _submission, rejection) => {
			applied.push(rejection);
			return rejection ?? { http: 200, body: { status: "accepted", best: true, rank: 1 } };
		},
		...overrides,
	};
	const response = await handle(new Request("http://local/submit_score", {
		method: "POST",
		headers: token ? { Authorization: `Bearer ${token}` } : {},
		body: typeof body === "string" ? body : JSON.stringify(body),
	}), backend);
	return { http: response.status, body: await response.json(), applied };
}

test("a plausible submission is applied", async () => {
	const { http, body, applied } = await send(example());
	assert.equal(http, 200);
	assert.deepEqual(body, { status: "accepted", best: true, rank: 1 });
	assert.deepEqual(applied, [null]);
});

test("a missing or expired token is refused before anything else", async () => {
	for (const token of ["", "old"]) {
		const { http, body, applied } = await send(example(), {}, token);
		assert.equal(http, 401);
		assert.equal(body.error, "unauthorized");
		assert.equal(applied.length, 0);
	}
});

test("a malformed payload names its field", async () => {
	const team = example().team;
	const cases: [string, unknown][] = [
		["body", "not json"],
		["version", { ...example(), version: 2 }],
		["submission_id", { ...example(), submission_id: "1" }],
		["mode", { ...example(), mode: "toString" }],
		["period", example({ period: "2026-11-28" })],
		["score", example({ score: -1 })],
		["team", example({ team: team.slice(1) })],
		["team", example({ team: [...team.slice(1), team[1]] })],
		["attempts", example({ attempts: 0 })],
	];
	for (const [field, body] of cases) {
		const reply = await send(body);
		assert.equal(reply.http, 400, field);
		assert.deepEqual(reply.body, { status: "rejected", error: "invalid_payload", detail: field });
		assert.equal(reply.applied.length, 0);
	}
});

test("an old game is told to update", async () => {
	const { http, body } = await send(example({ game_version: "0.1.9" }));
	assert.equal(http, 426);
	assert.equal(body.error, "outdated_version");
});

test("implausible scores are refused with their rule, and still counted", async () => {
	const team = example().team;
	const cases: [string, Partial<Submission>][] = [
		["level_above_max", { team: team.map((unit) => ({ ...unit, level: 61 })) }],
		["power_out_of_range", { team_power: 100 }],
		["power_out_of_range", { team_power: 100000 }],
		["attempts_above_max", { mode: "echo", period: "2026-11-28", attempts: 4 }],
		["score_above_ceiling", { score: 11000 * limits.damage_per_power + 1 }],
		["score_above_ceiling", { mode: "well", period: "all", score: 51 }],
	];
	for (const [rule, changes] of cases) {
		const { http, body, applied } = await send(example(changes));
		assert.equal(http, 422, rule);
		assert.equal(body.detail, rule);
		assert.equal(applied.length, 1);
	}
});

test("a failing backend answers server_error", async () => {
	const log = console.error;
	console.error = () => {};
	const { http, body } = await send(example(), {
		config: async () => {
			throw new Error("down");
		},
	});
	console.error = log;
	assert.equal(http, 500);
	assert.equal(body.error, "server_error");
});
