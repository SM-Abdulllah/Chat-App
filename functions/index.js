const {onDocumentCreated} = require("firebase-functions/v2/firestore");
const logger = require("firebase-functions/logger");
const admin = require("firebase-admin");


admin.initializeApp();

const invalidTokenCodes = new Set([
  "messaging/invalid-registration-token",
  "messaging/registration-token-not-registered",
]);

exports.myFunction = onDocumentCreated(
    "conversations/{conversationId}/messages/{messageId}",
    async (event) => {
  const snapshot = event.data;

  if (!snapshot) {
    logger.warn("Chat notification skipped because the message is missing.");
    return null;
  }

  const message = snapshot.data();
  const text = String(message.text || "").trim();
  const senderId = message.userId || "";
  const username = message.username || "Someone";
  const conversationId = event.params.conversationId;

  if (!text) {
    logger.warn("Chat notification skipped because the message text is empty.", {
      messageId: event.params.messageId,
      conversationId,
    });
    return null;
  }

  const conversationSnapshot = await admin
      .firestore()
      .collection("conversations")
      .doc(conversationId)
      .get();

  if (!conversationSnapshot.exists) {
    logger.warn("Chat notification skipped because the conversation is missing.", {
      messageId: event.params.messageId,
      conversationId,
    });
    return null;
  }

  const memberIds = conversationSnapshot.data().memberIds || [];
  const recipientIds = memberIds.filter((memberId) => memberId !== senderId);
  const tokenDocs = [];

  for (const recipientId of recipientIds) {
    const tokenSnapshot = await admin
        .firestore()
        .collection("users")
        .doc(recipientId)
        .collection("fcmTokens")
        .get();

    tokenDocs.push(...tokenSnapshot.docs);
  }

  if (tokenDocs.length === 0) {
    logger.info("No recipient FCM tokens found for chat notification.", {
      messageId: event.params.messageId,
      conversationId,
    });
    return null;
  }

  const body = text.length > 120 ? `${text.substring(0, 117)}...` : text;

  for (let index = 0; index < tokenDocs.length; index += 500) {
    const batchDocs = tokenDocs.slice(index, index + 500);
    const tokens = batchDocs.map((doc) => doc.data().token);

    const response = await admin.messaging().sendEachForMulticast({
      tokens,
      notification: {
        title: `${username} sent a message`,
        body,
      },
      data: {
        click_action: "FLUTTER_NOTIFICATION_CLICK",
        conversationId,
        messageId: event.params.messageId,
        senderId,
        type: "chat_message",
      },
      android: {
        priority: "high",
        notification: {
          sound: "default",
        },
      },
      apns: {
        payload: {
          aps: {
            sound: "default",
          },
        },
      },
    });

    await deleteInvalidTokens(batchDocs, response.responses);

    logger.info("Chat notification batch sent.", {
      messageId: event.params.messageId,
      conversationId,
      successCount: response.successCount,
      failureCount: response.failureCount,
    });
  }

  return null;
});

async function deleteInvalidTokens(tokenDocs, responses) {
  const invalidDocs = [];

  responses.forEach((result, index) => {
    const errorCode = result.error && result.error.code;

    if (result.success || !invalidTokenCodes.has(errorCode)) {
      return;
    }

    invalidDocs.push(tokenDocs[index].ref);
  });

  if (invalidDocs.length === 0) {
    return;
  }

  const batch = admin.firestore().batch();
  invalidDocs.forEach((docRef) => batch.delete(docRef));
  await batch.commit();
}
