const {onRequest} = require("firebase-functions/v2/https");
const admin = require("firebase-admin");
admin.initializeApp();

exports.sendUserNotification = onRequest(async (req, res) => {
  const userId = req.body.userId;

  if (!userId) {
    res.status(400).send("User ID is required.");
    return;
  }

  // Fetch user's notification settings from Firestore
  const userSettingsSnapshot = await admin.firestore()
      .collection("users")
      .doc(userId)
      .collection("notificationSettings")
      .doc("settings")
      .get();

  if (!userSettingsSnapshot.exists) {
    res.status(404).send("User settings not found.");
    return;
  }

  const settings = userSettingsSnapshot.data();
  const notificationsEnabled =
   settings && settings.notificationsEnabled || false;
  const frequency = settings && settings.frequency ? settings.frequency : 1; //

  if (notificationsEnabled) {
    const payload = {
      notification: {
        title: "Scheduled Notification",
        body: "This is your custom notification!",
      },
    };

    // Use frequency to set the delay for notification
    const notificationDelay = frequency * 60 * 1000; // Convert frequency

    setTimeout(async () => {
      try {
        await admin.messaging().sendToDevice(userId, payload);
        console.log("Notification sent!");
      } catch (error) {
        console.error("Error sending notification:", error);
      }
    }, notificationDelay);

    res.status(200).send(`Notification scheduled in ${frequency} minutes.`);
  } else {
    res.status(200).send("Notifications are disabled for this user.");
  }
});
