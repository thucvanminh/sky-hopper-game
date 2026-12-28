import { spawn } from "node:child_process";
import assert from "node:assert/strict";
import WebSocket from "ws";

const PORT = 18093;
const child = spawn(process.execPath, ["server.mjs"], {
  env: { ...process.env, PORT: String(PORT) },
  stdio: ["ignore", "pipe", "pipe"],
});

await new Promise((resolve) => {
  child.stdout.once("data", () => resolve());
});

function connect() {
  return new Promise((resolve, reject) => {
    const ws = new WebSocket(`ws://127.0.0.1:${PORT}`);
    ws.once("open", () => resolve(ws));
    ws.once("error", reject);
  });
}

function waitFor(ws, type) {
  return new Promise((resolve) => {
    const onMsg = (buf) => {
      const msg = JSON.parse(String(buf));
      if (msg.type === type) {
        ws.off("message", onMsg);
        resolve(msg);
      }
    };
    ws.on("message", onMsg);
  });
}

try {
  // 1. Learn room with 0 questions must be rejected with EMPTY_QUESTIONS
  const host = await connect();
  await waitFor(host, "welcome");

  host.send(
    JSON.stringify({
      type: "create_room",
      name: "Teacher",
      color_index: 0,
      mode: "dont_look_down",
      play_style: "learn",
      questions: [],
    })
  );
  const emptyErr = await waitFor(host, "error");
  assert.equal(emptyErr.code, "EMPTY_QUESTIONS");

  // Also reject when all questions are invalid
  host.send(
    JSON.stringify({
      type: "create_room",
      name: "Teacher",
      color_index: 0,
      mode: "dont_look_down",
      play_style: "learn",
      questions: [
        { q: "   ", correct: "A", wrong: ["B"] },
        { q: "No wrong", correct: "A", wrong: ["", "A"] },
      ],
    })
  );
  const invalidErr = await waitFor(host, "error");
  assert.equal(invalidErr.code, "EMPTY_QUESTIONS");

  // 2. Default Play room has play_style: "play" and question_count: 0
  host.send(
    JSON.stringify({
      type: "create_room",
      name: "Teacher",
      color_index: 0,
      mode: "dont_look_down",
    })
  );
  const playCreated = await waitFor(host, "room_created");
  assert.equal(playCreated.play_style, "play");
  assert.equal(playCreated.question_count, 0);
  assert.equal(playCreated.questions, undefined);

  // 3. Learn room with valid + messy questions and >100 capped cleanly to 100
  const rawQuestions = [
    {
      q: "  2 + 2 = ?  ",
      correct: " 4 ",
      wrong: ["3", " 3 ", "", "4", "5", "6", "7"],
    },
    {
      question: "A".repeat(250),
      answer: "B".repeat(120),
      wrong: ["C".repeat(120), "D"],
    },
    {
      q: "Dropped (no valid wrong)",
      correct: "Yes",
      wrong: ["Yes", "  "],
    },
  ];
  for (let i = 0; i < 110; i++) {
    rawQuestions.push({
      q: `Question #${i + 1}`,
      correct: `Correct ${i + 1}`,
      wrong: [`Wrong ${i + 1}a`, `Wrong ${i + 1}b`],
    });
  }

  host.send(
    JSON.stringify({
      type: "create_room",
      name: "Teacher",
      color_index: 2,
      mode: "dont_look_down",
      play_style: "learn",
      questions: rawQuestions,
    })
  );
  const learnCreated = await waitFor(host, "room_created");
  assert.equal(learnCreated.play_style, "learn");
  assert.equal(learnCreated.question_count, 100);
  assert.equal(learnCreated.questions.length, 100);
  assert.deepEqual(learnCreated.questions[0], {
    q: "2 + 2 = ?",
    correct: "4",
    wrong: ["3", "5", "6"],
  });
  assert.equal(learnCreated.questions[1].q.length, 220);
  assert.equal(learnCreated.questions[1].correct.length, 100);
  assert.equal(learnCreated.questions[1].wrong[0].length, 100);
  assert.equal(learnCreated.questions[1].wrong[1], "D");
  assert.equal(learnCreated.questions[2].q, "Question #1");

  // 4. Player 2 joining receives play_style: "learn" and exact sanitized questions
  const p2 = await connect();
  await waitFor(p2, "welcome");
  p2.send(
    JSON.stringify({
      type: "join_room",
      code: learnCreated.code,
      name: "Student",
      color_index: 4,
    })
  );
  const p2Joined = await waitFor(p2, "room_joined");
  assert.equal(p2Joined.play_style, "learn");
  assert.equal(p2Joined.question_count, 100);
  assert.deepEqual(p2Joined.questions, learnCreated.questions);

  // 5. game_started carries play_style: "learn" and questions
  const p2StartPromise = waitFor(p2, "game_started");
  const hostStartPromise = waitFor(host, "game_started");
  host.send(JSON.stringify({ type: "start_game", seed: 13579 }));
  const [hostStarted, p2Started] = await Promise.all([hostStartPromise, p2StartPromise]);
  assert.equal(hostStarted.play_style, "learn");
  assert.equal(hostStarted.question_count, 100);
  assert.deepEqual(hostStarted.questions, learnCreated.questions);
  assert.equal(p2Started.play_style, "learn");
  assert.equal(p2Started.question_count, 100);
  assert.deepEqual(p2Started.questions, learnCreated.questions);

  host.close();
  p2.close();
  console.log("PASS: learn room test (reject empty -> default play -> sanitize & cap 100 -> join sync -> game_started)");
} finally {
  child.kill();
}
