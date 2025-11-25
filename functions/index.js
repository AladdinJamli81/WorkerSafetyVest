const functions = require("firebase-functions");
const admin = require("firebase-admin");

admin.initializeApp();

exports.onWorkerAlert = functions.database
    .ref("/workers/{workerId}/latest/alerts")
    .onWrite(async (change, context) => {
      const workerId = context.params.workerId;
      const alerts = change.after.val();
      if (!alerts) return null;
      let title = "";
      let body = "";
      if (alerts.fallDetected) {
        title = "Fall Detected!";
        body = `${workerId} may have fallen.`;
      } else if (alerts.immobile) {
        title = "Worker Immobile!";
        body = `${workerId} has stopped moving.`;
      } else if (alerts.vitalAbnormal) {
        title = "Abnormal Vitals!";
        body = `${workerId} shows abnormal vital signs.`;
      } else if (alerts.emergencyButton) {
        title = "SOS Emergency!";
        body = `${workerId} pressed the emergency button!`;
      } else {
        return null;
      }
      return admin.messaging().sendToTopic("workerAlerts", {
        notification: {title, body},
        android: {priority: "high"},
      });
    });
