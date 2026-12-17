import { serve } from "https://deno.land/std@0.168.0/http/server.ts"
import admin from 'npm:firebase-admin';
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

let isFirebaseInitialized = false;

function initFirebase() {
  if (!isFirebaseInitialized) {
    const serviceAccountStr = Deno.env.get('FIREBASE_SERVICE_ACCOUNT');
    if (!serviceAccountStr) {
      throw new Error("FIREBASE_SERVICE_ACCOUNT is not set in Edge Function secrets");
    }
    const serviceAccount = JSON.parse(serviceAccountStr);
    admin.initializeApp({
      credential: admin.credential.cert(serviceAccount)
    });
    isFirebaseInitialized = true;
  }
}

serve(async (req) => {
  try {
    const { record, type, table } = await req.json();
    
    if (type !== 'INSERT' && !(table === 'chores' && type === 'UPDATE')) {
      return new Response(JSON.stringify({ message: "Ignored: not an insert or chore update" }), { status: 200 });
    }

    initFirebase();

    const supabase = createClient(
      Deno.env.get('SUPABASE_URL') ?? '',
      Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? ''
    );

    let notificationsToSend: Array<{
      userId: string;
      title: string;
      body: string;
      type?: string;
      data?: Record<string, string>;
    }> = [];

    // 1. Settlements (Payment requests)
    if (table === 'settlements') {
      if (record.status === 'pending') {
        const { data: sender } = await supabase.from('profiles').select('display_name').eq('id', record.paid_by).maybeSingle();
        const { data: space } = await supabase.from('households').select('name').eq('id', record.household_id).maybeSingle();
        const senderName = sender?.display_name || 'Someone';
        const spaceName = space?.name || 'your shared space';
        
        notificationsToSend.push({
          userId: record.paid_to,
          title: 'Settle Up Request 💳',
          body: `${senderName} requested you to settle a balance of ${record.amount} in ${spaceName}.`,
          type: 'settlement',
          data: {
            household_id: String(record.household_id || ''),
            type: 'settlement',
          }
        });
      }
    } 
    // 2. Space Invites
    else if (table === 'household_invites') {
      const { data: sender } = await supabase.from('profiles').select('display_name').eq('id', record.invited_by).maybeSingle();
      const { data: space } = await supabase.from('households').select('name').eq('id', record.household_id).maybeSingle();
      const senderName = sender?.display_name || 'A friend';
      const spaceName = space?.name || 'a space';
      
      notificationsToSend.push({
        userId: record.invited_user,
        title: 'New Space Invitation ✉️',
        body: `${senderName} invited you to join ${spaceName}!`,
        type: 'space_invite',
        data: {
          household_id: String(record.household_id || ''),
          type: 'space_invite',
        }
      });
    }
    // 3. Expenses
    else if (table === 'expenses') {
      const payerId = Object.keys(record.paid_by || {})[0];
      const { data: payer } = await supabase.from('profiles').select('display_name').eq('id', payerId).maybeSingle();
      const { data: space } = await supabase.from('households').select('name, currency').eq('id', record.household_id).maybeSingle();
      const payerName = payer?.display_name || 'Someone';
      const spaceName = space?.name || 'your shared space';
      const title = record.title || 'An expense';

      if (record.splits && typeof record.splits === 'object') {
        for (const [uid, amount] of Object.entries(record.splits)) {
          if (uid !== payerId && Number(amount) > 0) {
            notificationsToSend.push({
              userId: uid,
              title: 'New Shared Expense 💰',
              body: `${payerName} added '${title}' in ${spaceName}. You owe ${amount}.`,
              type: 'expense',
              data: {
                household_id: String(record.household_id || ''),
                type: 'expense',
              }
            });
          }
        }
      }
    }
    // 4. Friend Direct Messages
    else if (table === 'messages') {
      const { data: sender } = await supabase.from('profiles').select('display_name').eq('id', record.sender_id).maybeSingle();
      const senderName = sender?.display_name || 'Friend';
      
      notificationsToSend.push({
        userId: record.receiver_id,
        title: senderName,
        body: record.content || 'Sent you a message',
        type: 'direct_chat',
        data: {
          sender_id: String(record.sender_id || ''),
          type: 'direct_chat',
        }
      });
    }
    // 5. Space Group Messages
    else if (table === 'space_messages') {
      const { data: sender } = await supabase.from('profiles').select('display_name').eq('id', record.sender_id).maybeSingle();
      const { data: space } = await supabase.from('households').select('name').eq('id', record.household_id).maybeSingle();
      const senderName = sender?.display_name || 'Member';
      const spaceName = space?.name || 'Space';

      const { data: members } = await supabase
        .from('household_members')
        .select('user_id')
        .eq('household_id', record.household_id)
        .neq('user_id', record.sender_id);

      if (members && members.length > 0) {
        for (const m of members) {
          notificationsToSend.push({
            userId: m.user_id,
            title: spaceName,
            body: `${senderName}: ${record.content || 'New message'}`,
            type: 'space_chat',
            data: {
              household_id: String(record.household_id || ''),
              sender_id: String(record.sender_id || ''),
              type: 'space_chat',
            }
          });
        }
      }
    }
    // 6. Chores (Assignments & Updates)
    else if (table === 'chores') {
      const { data: creator } = await supabase.from('profiles').select('display_name').eq('id', record.created_by).maybeSingle();
      const { data: space } = await supabase.from('households').select('name').eq('id', record.household_id).maybeSingle();
      const creatorName = creator?.display_name || 'A housemate';
      const spaceName = space?.name || 'your space';
      const choreTitle = record.title || 'Chore';

      const assignedUids = new Set<string>();
      const assignedTo = (record.assigned_to || '').trim();
      const isAnyone = !assignedTo || assignedTo.toLowerCase() === 'anyone' || assignedTo.toLowerCase() === 'everyone';

      if (!isAnyone && assignedTo !== record.created_by) {
        assignedUids.add(assignedTo);
      }

      if (Array.isArray(record.rotation_list)) {
        for (const uid of record.rotation_list) {
          if (uid && uid !== record.created_by) {
            assignedUids.add(uid);
          }
        }
      }

      if (isAnyone) {
        const { data: members } = await supabase
          .from('household_members')
          .select('user_id')
          .eq('household_id', record.household_id)
          .neq('user_id', record.created_by);

        if (members) {
          for (const m of members) {
            assignedUids.add(m.user_id);
          }
        }
      }

      for (const targetUid of assignedUids) {
        notificationsToSend.push({
          userId: targetUid,
          title: `🧹 Chore Assigned: ${choreTitle}`,
          body: `${creatorName} assigned you '${choreTitle}' in ${spaceName}.`,
          type: 'chore',
          data: {
            household_id: String(record.household_id || ''),
            chore_id: String(record.id || ''),
            type: 'chore',
          }
        });
      }
    }
    
    if (notificationsToSend.length === 0) {
      return new Response(JSON.stringify({ message: "No notifications to send" }), { status: 200 });
    }

    // Process push delivery
    for (const notif of notificationsToSend) {
      const { data: profile } = await supabase
        .from('profiles')
        .select('fcm_tokens')
        .eq('id', notif.userId)
        .maybeSingle();

      if (profile && Array.isArray(profile.fcm_tokens) && profile.fcm_tokens.length > 0) {
        const rawTokens = profile.fcm_tokens as string[];
        const tokens = Array.from(new Set(rawTokens.filter((t) => typeof t === 'string' && t.trim().length > 0 && !t.startsWith('ss_mascot:'))));

        for (const token of tokens) {
          try {
            await admin.messaging().send({
              token: token,
              notification: {
                title: notif.title,
                body: notif.body,
              },
              data: {
                title: notif.title,
                body: notif.body,
                type: notif.type || '',
                click_action: 'FLUTTER_NOTIFICATION_CLICK',
                ...(notif.data || {})
              },
              android: {
                priority: 'high',
                notification: {
                  channelId: 'homehq_channel_id',
                  priority: 'high',
                  sound: 'default',
                  defaultSound: true,
                  defaultVibrateTimings: true,
                  visibility: 'public',
                  clickAction: 'FLUTTER_NOTIFICATION_CLICK',
                },
              },
              apns: {
                headers: {
                  'apns-priority': '10',
                },
                payload: {
                  aps: {
                    alert: {
                      title: notif.title,
                      body: notif.body,
                    },
                    sound: 'default',
                    badge: 1,
                  },
                },
              },
            });
          } catch (tokenErr: any) {
            console.error(`Error sending push to token for user ${notif.userId}:`, tokenErr?.message);
          }
        }
      }
    }

    return new Response(JSON.stringify({ success: true, count: notificationsToSend.length }), {
      headers: { 'Content-Type': 'application/json' },
    });
  } catch (error: any) {
    console.error('[send-fcm Error]:', error);
    return new Response(JSON.stringify({ error: error.message }), {
      headers: { 'Content-Type': 'application/json' },
      status: 400,
    });
  }
})
