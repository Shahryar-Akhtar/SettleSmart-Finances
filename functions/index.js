const functions = require('firebase-functions');
const admin = require('firebase-admin');
admin.initializeApp();

// 1. Notify on New Expense
exports.onNewExpense = functions.firestore
  .document('households/{householdId}/expenses/{expenseId}')
  .onCreate(async (snap, context) => {
    const expense = snap.data();
    const householdId = context.params.householdId;
    
    const householdSnap = await admin.firestore().collection('households').doc(householdId).get();
    if (!householdSnap.exists) return null;
    const household = householdSnap.data();
    
    const memberIds = household.memberIds || [];
    const targetIds = memberIds.filter(id => id !== expense.paidById);
    if (targetIds.length === 0) return null;

    const tokens = [];
    for (const uid of targetIds) {
      const userSnap = await admin.firestore().collection('users').doc(uid).get();
      if (userSnap.exists) {
        const userTokens = userSnap.data().fcmTokens || [];
        tokens.push(...userTokens);
      }
    }
    
    if (tokens.length === 0) return null;

    const payload = {
      notification: {
        title: 'New Expense Added',
        body: \ added a new expense: \,
      }
    };
    
    return admin.messaging().sendToDevice(tokens, payload);
  });

// 2. Notify on Friend Request
exports.onFriendRequest = functions.firestore
  .document('friend_requests/{requestId}')
  .onCreate(async (snap, context) => {
    const request = snap.data();
    
    const targetUserId = request.toUserId;
    const userSnap = await admin.firestore().collection('users').doc(targetUserId).get();
    
    if (!userSnap.exists) return null;
    const tokens = userSnap.data().fcmTokens || [];
    if (tokens.length === 0) return null;

    const payload = {
      notification: {
        title: 'New Friend Request',
        body: \ sent you a friend request!,
      }
    };

    return admin.messaging().sendToDevice(tokens, payload);
  });

// 3. Notify on Chore Creation
exports.onNewChore = functions.firestore
  .document('households/{householdId}/chores/{choreId}')
  .onCreate(async (snap, context) => {
    const chore = snap.data();
    const householdId = context.params.householdId;
    
    const assignees = chore.assigneeIds || [];
    if (assignees.length === 0) return null;

    const tokens = [];
    for (const uid of assignees) {
      const userSnap = await admin.firestore().collection('users').doc(uid).get();
      if (userSnap.exists) {
        const userTokens = userSnap.data().fcmTokens || [];
        tokens.push(...userTokens);
      }
    }
    
    if (tokens.length === 0) return null;

    const payload = {
      notification: {
        title: 'New Chore Assigned',
        body: You have been assigned a new chore: \,
      }
    };
    
    return admin.messaging().sendToDevice(tokens, payload);
  });
