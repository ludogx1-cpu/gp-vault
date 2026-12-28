const cron = require('node-cron');
const { admin } = require('./firebaseService');

// Hourly reminders made players switch notifications off. Each player now gets at
// most one every 6 hours, even if /cron/trigger-pet-reminders is called more often.
// The gap is slightly under 6 hours so a job that starts a little early still counts.
const REMINDER_GAP_MS = 6 * 60 * 60 * 1000 - 10 * 60 * 1000;

const runPetCareLogic = async () => {
  console.log('Running pet care reminder logic...');
  try {
    const db = admin.firestore();
    
    // Query users with pets needing attention (pet_hunger < 30 or pet_sick)
    const snapshot = await db.collectionGroup('pet')
      .where('pet_hunger', '<', 45)
      .limit(100)
      .get();

    if (snapshot.empty) {
      console.log('No hungry pets found right now.');
      return;
    }

    const now = Date.now();
    const tokens = [];
    const reminded = [];
    for (const petDoc of snapshot.docs) {
      const uid = petDoc.ref.parent.parent.id;
      const userDoc = await db.collection('users').doc(uid).get();
      if (userDoc.exists) {
        const data = userDoc.data();
        const due = now - Number(data.last_pet_reminder || 0) >= REMINDER_GAP_MS;
        if (data.fcm_token && due) {
          tokens.push(data.fcm_token);
          reminded.push(userDoc.ref);
        }
      }
    }

    if (tokens.length > 0) {
      // Send notification to hungry pet owners
      const message = {
        notification: {
          title: 'Golden Paw 🐾',
          body: '🐶 Woof! Your Shiba is getting hungry! Log in to feed your pet and keep your bonus active!'
        },
        tokens: tokens
      };

      const response = await admin.messaging().sendEachForMulticast(message);
      await Promise.all(reminded.map((ref) => ref.update({ last_pet_reminder: now })));
      console.log(`Pet reminder notifications sent to ${response.successCount} users.`);
    }
  } catch (error) {
    console.error('Error running pet cron logic:', error);
  }
};

function startPetCronService() {
  // Every 6 hours, UK time, leaving out 1am so nobody is woken up
  cron.schedule('0 7,13,19 * * *', runPetCareLogic, { timezone: 'Europe/London' });

  console.log('Pet Care Reminder Cron Service initialized (Runs at 7am, 1pm and 7pm UK).');
}

module.exports = { startPetCronService, runPetCareLogic };
