import * as admin from "firebase-admin";
import * as functions from "firebase-functions";
import fetch from "node-fetch";

admin.initializeApp();
const firestore = admin.firestore();

type SendChatInput = {
  uid: string;
  text: string;
  threadId?: string;
};

type SendChatOutput = {
  messageId: string;
  threadId: string;
  answer: string;
  usage?: {
    promptTokens?: number;
    completionTokens?: number;
  };
};

// 簡易バリデーション
function assertValid(input: SendChatInput, context: functions.https.CallableContext) {
  if (!context.auth?.uid) {
    throw new functions.https.HttpsError("unauthenticated", "Authentication required.");
  }
  if (context.auth.uid !== input.uid) {
    throw new functions.https.HttpsError("permission-denied", "UID mismatch.");
  }
  if (!input.text || input.text.length < 1 || input.text.length > 4000) {
    throw new functions.https.HttpsError("invalid-argument", "text must be 1..4000 chars.");
  }
}

async function callOpenAI(prompt: string): Promise<{ answer: string; promptTokens?: number; completionTokens?: number; }> {
  const apiKey = await functions.params.instance().accessSecret("OPENAI_API_KEY");
  if (!apiKey) {
    throw new functions.https.HttpsError("failed-precondition", "OPENAI_API_KEY is not set.");
  }
  const model = process.env.MODEL || "gpt-4o-mini";

  const response = await fetch("https://api.openai.com/v1/chat/completions", {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      "Authorization": `Bearer ${apiKey}`,
    },
    body: JSON.stringify({
      model,
      messages: [
        { role: "system", content: "You are a helpful assistant for a Japanese mobile app." },
        { role: "user", content: prompt },
      ],
      temperature: 0.3,
    }),
  });

  if (!response.ok) {
    const text = await response.text();
    throw new functions.https.HttpsError("internal", `OpenAI error: ${response.status} ${text}`);
  }

  const data = await response.json() as any;
  const answer = data?.choices?.[0]?.message?.content ?? "";
  const promptTokens = data?.usage?.prompt_tokens;
  const completionTokens = data?.usage?.completion_tokens;

  return { answer, promptTokens, completionTokens };
}

export const sendChat = functions
  .runWith({ memory: "512MB", timeoutSeconds: 60 })
  .https.onCall(async (data: SendChatInput, context): Promise<SendChatOutput> => {
    assertValid(data, context);
    const { uid, text } = data;
    const threadId = data.threadId || firestore.collection("users").doc(uid).collection("threads").doc().id;
    const now = admin.firestore.Timestamp.now();

    // 保存: user メッセージ
    const userMessageRef = firestore
      .collection("users").doc(uid)
      .collection("threads").doc(threadId)
      .collection("messages").doc();

    await userMessageRef.set({
      role: "user",
      text,
      createdAt: now,
      uid,
    });

    // OpenAI 呼び出し
    let answer = "";
    let usage: { promptTokens?: number; completionTokens?: number } | undefined;
    try {
      const result = await callOpenAI(text);
      answer = result.answer;
      usage = { promptTokens: result.promptTokens, completionTokens: result.completionTokens };
    } catch (e: any) {
      if (e?.code === "resource-exhausted") {
        throw new functions.https.HttpsError("resource-exhausted", "Rate limit exceeded.");
      }
      throw e;
    }

    // 保存: assistant メッセージ
    const assistantMessageRef = firestore
      .collection("users").doc(uid)
      .collection("threads").doc(threadId)
      .collection("messages").doc();

    await assistantMessageRef.set({
      role: "assistant",
      text: answer,
      createdAt: admin.firestore.Timestamp.now(),
      uid,
      tokensPrompt: usage?.promptTokens,
      tokensCompletion: usage?.completionTokens,
    });

    return {
      messageId: assistantMessageRef.id,
      threadId,
      answer,
      usage,
    };
  });


