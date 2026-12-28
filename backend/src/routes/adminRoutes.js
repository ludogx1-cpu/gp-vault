const express = require('express');
const { admin, verifyFirebaseToken, isAdmin } = require('../services/firebaseService');
const router = express.Router();

router.post('/add-update', verifyFirebaseToken, async (req, res) => {
  try {
    if (!req.user) {
      return res.status(401).json({ success: false, error: 'Authentication required' });
    }

    if (!(await isAdmin(req.user.uid))) {
      return res.status(403).json({ success: false, error: 'Access Denied: Admins only.' });
    }

    const { title, message } = req.body;
    if (!title || !message) {
      return res.status(400).json({ success: false, error: 'Missing title or message' });
    }

    await admin.firestore().collection('updates').add({
      title,
      message,
      timestamp: admin.firestore.Timestamp.now(),
    });

    console.log('Admin update posted:', title);
    res.json({ success: true, message: 'Update posted successfully to all users!' });
  } catch (error) {
    console.error('add-update error:', error.message || error);
    res.status(500).json({ success: false, error: 'Failed to post update' });
  }
});

router.delete('/delete-update/:id', verifyFirebaseToken, async (req, res) => {
  try {
    if (!req.user) {
      return res.status(401).json({ success: false, error: 'Authentication required' });
    }

    if (!(await isAdmin(req.user.uid))) {
      return res.status(403).json({ success: false, error: 'Admins only.' });
    }

    const docId = req.params.id;
    await admin.firestore().collection('updates').doc(docId).delete();
    
    res.json({ success: true, message: 'Deleted successfully' });
  } catch (error) {
    console.error('delete-update error:', error);
    res.status(500).json({ success: false, error: 'Failed to delete update' });
  }
});

// Newsletter sign-ups, for importing into Substack. Admin only: emails are
// de-duplicated (case-insensitive), lower-cased and sorted.
router.get('/subscribers', verifyFirebaseToken, async (req, res) => {
  try {
    if (!req.user) return res.status(401).json({ success: false, error: 'Authentication required' });
    if (!(await isAdmin(req.user.uid))) {
      return res.status(403).json({ success: false, error: 'Access Denied: Admins only.' });
    }
    const snap = await admin.firestore().collection('subscribers').get();
    const emails = new Set();
    for (const doc of snap.docs) {
      const email = String((doc.data() || {}).email || '').trim().toLowerCase();
      if (/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email)) emails.add(email);
    }
    res.json({ success: true, emails: [...emails].sort() });
  } catch (error) {
    console.error('subscribers export error:', error.message || error);
    res.status(500).json({ success: false, error: 'Failed to load subscribers' });
  }
});

// Owner alerts: withdrawals over the daily limit and deposits that need checking.
router.get('/alerts', verifyFirebaseToken, async (req, res) => {
  try {
    if (!req.user) return res.status(401).json({ success: false, error: 'Authentication required' });
    if (!(await isAdmin(req.user.uid))) return res.status(403).json({ success: false, error: 'Admins only.' });
    const wantDone = req.query.status === 'done';
    const snap = await admin.firestore().collection('admin_alerts').orderBy('timestamp', 'desc').limit(200).get();
    const alerts = snap.docs
      .map((doc) => ({ id: doc.id, ...doc.data() }))
      .filter((alert) => Boolean(alert.acknowledged) === wantDone)
      .map((alert) => ({
        id: alert.id,
        type: alert.type || '',
        message: alert.message || '',
        address: alert.address || '',
        attempts: alert.attempts || 1,
        timestamp: alert.timestamp ? alert.timestamp.toDate().toISOString() : null,
      }));
    res.json({ success: true, alerts });
  } catch (error) {
    console.error('List alerts error:', error);
    res.status(500).json({ success: false, error: 'Failed to load alerts' });
  }
});

router.post('/alerts/:id/done', verifyFirebaseToken, async (req, res) => {
  try {
    if (!req.user) return res.status(401).json({ success: false, error: 'Authentication required' });
    if (!(await isAdmin(req.user.uid))) return res.status(403).json({ success: false, error: 'Admins only.' });
    const ref = admin.firestore().collection('admin_alerts').doc(req.params.id);
    if (!(await ref.get()).exists) return res.status(404).json({ success: false, error: 'Alert not found' });
    await ref.update({ acknowledged: true, acknowledged_at: admin.firestore.FieldValue.serverTimestamp() });
    res.json({ success: true });
  } catch (error) {
    console.error('Close alert error:', error);
    res.status(500).json({ success: false, error: 'Failed to update alert' });
  }
});

module.exports = router;
