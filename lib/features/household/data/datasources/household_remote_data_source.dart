import 'dart:async';
import 'package:flutter/foundation.dart';

import 'package:homehq/core/error/exceptions.dart';
import 'package:injectable/injectable.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthException;
import 'package:homehq/features/expense/domain/utils/expense_cache_manager.dart';
import '../../../dashboard/data/repositories/dashboard_repository_impl.dart';
import '../../../budget/services/budget_service.dart';

import '../../../../core/services/currency_exchange_service.dart';
import '../../../expense/data/models/expense_model.dart';
import '../../../expense/domain/usecases/get_balances.dart';
import '../models/household_member_model.dart';
import '../models/household_model.dart';

abstract class HouseholdRemoteDataSource {
  Future<HouseholdModel> createHousehold(String name, String currency);
  Future<HouseholdModel> joinHousehold(String inviteCode);
  Future<HouseholdModel?> autoJoinHouseholdByCode(String inviteCode);
  Future<void> addFriendToHousehold(String friendId, String householdId);
  Future<void> leaveHousehold(String householdId, {bool keepExpenses = false, String? newAdminId});
  Future<void> deleteHousehold(String householdId);
  Future<List<HouseholdMemberModel>> getHouseholdMembers(String householdId);
  Future<void> setActiveHousehold(String householdId);
  Stream<HouseholdModel> watchHousehold(String householdId);
  Future<List<HouseholdModel>> getUserHouseholds();
}

@LazySingleton(as: HouseholdRemoteDataSource)
class HouseholdRemoteDataSourceImpl implements HouseholdRemoteDataSource {
  final SupabaseClient _supabase;

  HouseholdRemoteDataSourceImpl(this._supabase);

  String _generateInviteCode() {
    final random = DateTime.now().millisecondsSinceEpoch;
    // Just a simple random string for invite code
    return 'HQ${(random % 1000000).toString().padLeft(6, '0')}';
  }

  @override
  Future<HouseholdModel> createHousehold(String name, String currency) async {
    final user = _supabase.auth.currentUser;
    if (user == null) {
      throw const AuthException(message: 'User not authenticated');
    }

    try {
      final inviteCode = _generateInviteCode();
      final now = DateTime.now().toIso8601String();

      // Insert household
      final householdData = await _supabase
          .from('households')
          .insert({
            'name': name,
            'invite_code': inviteCode,
            'created_by': user.id,
            'currency': currency,
            'created_at': now,
            'updated_at': now,
          })
          .select()
          .single();

      // Insert membership
      await _supabase.from('household_members').insert({
        'household_id': householdData['id'],
        'user_id': user.id,
        'role': 'admin',
        'joined_at': now,
      });

      // Update active household
      await _supabase
          .from('profiles')
          .update({'active_household_id': householdData['id']})
          .eq('id', user.id);

      return HouseholdModel.fromSupabase(
        householdData,
        memberIds: [user.id],
        roles: {user.id: 'admin'},
      );
    } on PostgrestException catch (e) {
      if (e.code == "23505") {
        throw const ServerException(
          message: "A space with this name or code already exists.",
        );
      }
      throw ServerException(message: e.message);
    } catch (e) {
      if (e is ServerException) rethrow;
      throw ServerException(message: e.toString());
    }
  }

  @override
  Future<HouseholdModel> joinHousehold(String inviteCode) async {
    final user = _supabase.auth.currentUser;
    if (user == null) {
      throw const AuthException(message: 'User not authenticated');
    }

    try {
      final cleanCode = inviteCode.replaceAll('-', '').trim();
      final hyphenatedCode = cleanCode.startsWith('HQ')
          ? 'HQ-${cleanCode.substring(2)}'
          : cleanCode;

      var results = await _supabase
          .from('households')
          .select()
          .eq('invite_code', inviteCode)
          .limit(1);

      if (results.isEmpty) {
        final altCode = inviteCode.contains('-') ? cleanCode : hyphenatedCode;
        results = await _supabase
            .from('households')
            .select()
            .eq('invite_code', altCode)
            .limit(1);
      }

      if (results.isEmpty) {
        throw const ServerException(message: 'Invalid invite code');
      }

      final household = results.first;
      final householdId = household['id'] as String;

      // Check if user is already a member of this space
      final existingMembership = await _supabase
          .from('household_members')
          .select('role')
          .eq('household_id', householdId)
          .eq('user_id', user.id)
          .maybeSingle();

      if (existingMembership != null) {
        throw const ServerException(message: 'You are already in the space.');
      }

      // Insert membership with explicit UTC join timestamp
      final joinedAtStr = DateTime.now().toUtc().toIso8601String();
      await _supabase.from('household_members').insert({
        'household_id': householdId,
        'user_id': user.id,
        'role': 'member',
        'joined_at': joinedAtStr,
      });

      // Purge any stale cached expenses for this household so it starts fresh!
      ExpenseCacheManager.removeHouseholdExpenses(householdId);
      DashboardRepositoryImpl.clearCache(householdId);
      BudgetService.clearHouseholdCache(householdId);

      // Update active household
      await _supabase
          .from('profiles')
          .update({'active_household_id': household['id']})
          .eq('id', user.id);

      return HouseholdModel.fromSupabase(household);
    } on PostgrestException catch (e) {
      if (e.code == "23505") {
        throw const ServerException(
          message: "You are already in the space.",
        );
      }
      throw ServerException(message: e.message);
    } catch (e) {
      if (e is ServerException) rethrow;
      throw ServerException(message: e.toString());
    }
  }

  @override
  Future<HouseholdModel?> autoJoinHouseholdByCode(String inviteCode) async {
    final user = _supabase.auth.currentUser;
    if (user == null) {
      throw const AuthException(message: 'User not authenticated');
    }

    try {
      final cleanCode = inviteCode.replaceAll('-', '').trim();
      final hyphenatedCode = cleanCode.startsWith('HQ')
          ? 'HQ-${cleanCode.substring(2)}'
          : cleanCode;

      var results = await _supabase
          .from('households')
          .select()
          .ilike('invite_code', inviteCode.trim())
          .limit(1);

      if (results.isEmpty) {
        final altCode = inviteCode.contains('-') ? cleanCode : hyphenatedCode;
        results = await _supabase
            .from('households')
            .select()
            .ilike('invite_code', altCode)
            .limit(1);
      }

      if (results.isEmpty && !cleanCode.startsWith('HQ')) {
        results = await _supabase
            .from('households')
            .select()
            .ilike('invite_code', 'HQ$cleanCode')
            .limit(1);
      }

      if (results.isEmpty) {
        return null;
      }

      final household = results.first;
      final householdId = household['id'] as String;

      // Check if user is already a member of this space
      final existingMembership = await _supabase
          .from('household_members')
          .select('role')
          .eq('household_id', householdId)
          .eq('user_id', user.id)
          .maybeSingle();

      if (existingMembership == null) {
        final joinedAtStr = DateTime.now().toUtc().toIso8601String();
        await _supabase.from('household_members').insert({
          'household_id': householdId,
          'user_id': user.id,
          'role': 'member',
          'joined_at': joinedAtStr,
        });

        // Purge any stale cached expenses for this household so it starts fresh!
        ExpenseCacheManager.removeHouseholdExpenses(householdId);
        DashboardRepositoryImpl.clearCache(householdId);
        BudgetService.clearHouseholdCache(householdId);
      }

      // Update active household in profiles
      await _supabase
          .from('profiles')
          .update({'active_household_id': householdId})
          .eq('id', user.id);

      return HouseholdModel.fromSupabase(household);
    } catch (e) {
      debugPrint('autoJoinHouseholdByCode error: $e');
      return null;
    }
  }

  @override
  Future<void> addFriendToHousehold(String friendId, String householdId) async {
    try {
      final user = _supabase.auth.currentUser;
      if (user == null) throw const ServerException(message: 'Not logged in');

      // Check if they are already in the household
      final existing = await _supabase
          .from('household_members')
          .select('user_id')
          .eq('household_id', householdId)
          .eq('user_id', friendId)
          .maybeSingle();
      if (existing != null) {
        throw const ServerException(
          message: 'User is already a member of this space',
        );
      }

      // Check if there is an existing invite
      final existingInvite = await _supabase
          .from('household_invites')
          .select('id, status')
          .eq('household_id', householdId)
          .eq('invited_user', friendId)
          .maybeSingle();

      if (existingInvite != null) {
        if (existingInvite['status'] == 'pending') {
          throw const ServerException(
            message: 'The friend username is already invited. Wait for them to respond.',
          );
        } else {
          // They previously rejected or left, clean up old invite record first
          try {
            await _supabase
                .from('household_invites')
                .delete()
                .eq('household_id', householdId)
                .eq('invited_user', friendId);
          } catch (_) {}
          await _supabase.from('household_invites').insert({
            'household_id': householdId,
            'invited_by': user.id,
            'invited_user': friendId,
            'status': 'pending',
          });
        }
      } else {
        await _supabase.from('household_invites').insert({
          'household_id': householdId,
          'invited_by': user.id,
          'invited_user': friendId,
          'status': 'pending',
        });
      }

      // Invoke FCM
      try {
        await _supabase.functions.invoke(
          'send-fcm',
          body: {
            'type': 'INSERT',
            'table': 'household_invites',
            'record': {
              'household_id': householdId,
              'invited_by': user.id,
              'invited_user': friendId,
              'status': 'pending',
            },
          },
        );
      } catch (_) {}
    } on PostgrestException catch (e) {
      if (e.code == "23505") {
        throw const ServerException(
          message: "The friend username is already invited.",
        );
      }
      throw ServerException(message: e.message);
    } catch (e) {
      throw ServerException(message: e.toString());
    }
  }

  @override
  Future<void> deleteHousehold(String householdId) async {
    try {
      final user = _supabase.auth.currentUser;
      if (user == null) throw const ServerException(message: 'Not logged in');

      await _supabase
          .from('households')
          .delete()
          .eq('id', householdId)
          .eq('created_by', user.id);

      final profile = await _supabase
          .from('profiles')
          .select('active_household_id')
          .eq('id', user.id)
          .single();
      if (profile['active_household_id'] == householdId) {
        await _supabase
            .from('profiles')
            .update({'active_household_id': null})
            .eq('id', user.id);
      }
    } on PostgrestException catch (e) {
      throw ServerException(message: e.message);
    } catch (e) {
      if (e is ServerException) rethrow;
      throw ServerException(message: e.toString());
    }
  }

  @override
  Future<void> leaveHousehold(
    String householdId, {
    bool keepExpenses = false,
    String? newAdminId,
  }) async {
    final user = _supabase.auth.currentUser;
    if (user == null) {
      throw const AuthException(message: 'User not authenticated');
    }

    try {
      // 1. ACTIVE DEBT CHECK:
      // Verify whether the leaving user has active/unsettled debts in this household.
      // If any active debt exists (user owes or is owed), leaving is strictly blocked!
      final expensesData = await _supabase
          .from('expenses')
          .select()
          .eq('household_id', householdId);
      final membersData = await _supabase
          .from('household_members')
          .select('user_id, role, profiles(id, display_name, email, photo_url)')
          .eq('household_id', householdId);

      final expenses = (expensesData as List)
          .map((e) => ExpenseModel.fromSupabase(Map<String, dynamic>.from(e as Map)))
          .toList();
      final members = (membersData as List)
          .map((m) => HouseholdMemberModel.fromSupabase(Map<String, dynamic>.from(m as Map)))
          .toList();

      List<Map<String, dynamic>> settlements = [];
      try {
        final settlementsData = await _supabase
            .from('settlements')
            .select('id, household_id, paid_by, paid_to, amount, status')
            .eq('household_id', householdId)
            .eq('status', 'completed');
        settlements = List<Map<String, dynamic>>.from(settlementsData);
      } catch (_) {}

      final balances = GetBalances.calculateBalances(expenses, members, settlements: settlements);
      final userDebts = balances.where((b) =>
          (b.fromUserId == user.id || b.toUserId == user.id) && b.amount > 0.01).toList();

      if (userDebts.isNotEmpty) {
        final owes = userDebts.where((b) => b.fromUserId == user.id).toList();
        if (owes.isNotEmpty) {
          final first = owes.first;
          throw ServerException(
            message: 'Cannot leave space: You owe ${first.toUserName} ${first.amount.toStringAsFixed(2)}. All active debts must be settled before leaving.',
          );
        } else {
          final first = userDebts.first;
          throw ServerException(
            message: 'Cannot leave space: ${first.fromUserName} owes you ${first.amount.toStringAsFixed(2)}. All active debts must be settled before leaving.',
          );
        }
      }

      // 2. CHECK ROLE OF LEAVING USER
      final hhRes = await _supabase
          .from('households')
          .select('created_by')
          .eq('id', householdId)
          .maybeSingle();
      final myMembership = await _supabase
          .from('household_members')
          .select('role')
          .eq('household_id', householdId)
          .eq('user_id', user.id)
          .maybeSingle();
      final bool isLeavingUserAdmin =
          (myMembership?['role']?.toString().toLowerCase() == 'admin') ||
          (hhRes != null && hhRes['created_by'] == user.id);

      // 3. CHECK REMAINING MEMBERS
      final remainingMembersData = await _supabase
          .from('household_members')
          .select('user_id, role, joined_at')
          .eq('household_id', householdId)
          .neq('user_id', user.id)
          .order('joined_at', ascending: true);
      final remainingList = List<Map<String, dynamic>>.from(remainingMembersData);

      // 4. ADMIN SUCCESSION & OWNERSHIP TRANSFER
      String? designatedAdminId = (newAdminId != null && newAdminId.isNotEmpty) ? newAdminId : null;
      if (remainingList.isNotEmpty && isLeavingUserAdmin) {
        if (designatedAdminId == null) {
          final existingOtherAdmins = remainingList
              .where((m) => m['role']?.toString().toLowerCase() == 'admin')
              .toList();
          if (existingOtherAdmins.isNotEmpty) {
            designatedAdminId = existingOtherAdmins.first['user_id'] as String;
          } else {
            // Promote longest-standing remaining member (earliest joined_at)
            final successor = remainingList.first;
            designatedAdminId = successor['user_id'] as String;
          }
        }

        // Promote the chosen/successor member to admin role
        await _supabase
            .from('household_members')
            .update({'role': 'admin'})
            .eq('household_id', householdId)
            .eq('user_id', designatedAdminId);

        // Transfer households.created_by to the new admin to prevent deletion cascades
        await _supabase
            .from('households')
            .update({
              'created_by': designatedAdminId,
              'updated_at': DateTime.now().toIso8601String(),
            })
            .eq('id', householdId);
      }

      if (keepExpenses) {
        final personalHhRes = await _supabase
            .from('households')
            .select('id, currency')
            .eq('created_by', user.id)
            .ilike('name', 'personal')
            .maybeSingle();

        if (personalHhRes != null) {
          final personalHhId = personalHhRes['id'] as String;
          final personalCurrency =
              (personalHhRes['currency'] as String?) ?? 'USD';

          final spaceRes = await _supabase
              .from('households')
              .select('name, currency')
              .eq('id', householdId)
              .maybeSingle();
          final spaceName = spaceRes?['name'] as String? ?? 'Space';
          final spaceCurrency = spaceRes?['currency'] as String? ?? 'USD';

          final expensesData = await _supabase
              .from('expenses')
              .select()
              .eq('household_id', householdId);

          for (final exp in (expensesData as List)) {
            final splits = exp['splits'] as Map<String, dynamic>? ?? {};
            final paidBy = exp['paid_by'] as Map<String, dynamic>? ?? {};
            final originalAmount = (exp['amount'] as num?)?.toDouble() ?? 0.0;
            final category = exp['category'] as String? ?? 'Other';
            final title = exp['title'] as String? ?? 'Expense';
            final date =
                exp['date'] as String? ?? DateTime.now().toIso8601String();

            double myShare = 0.0;
            if (splits.containsKey(user.id)) {
              myShare = (splits[user.id] as num).toDouble();
            } else if (paidBy.containsKey(user.id) && splits.isEmpty) {
              myShare = originalAmount;
            } else if (paidBy.containsKey(user.id)) {
              myShare = (paidBy[user.id] as num).toDouble();
            }

            if (myShare > 0) {
              double convertedShare = myShare;
              if (spaceCurrency != personalCurrency) {
                convertedShare = CurrencyExchangeService.convert(
                  myShare,
                  spaceCurrency,
                  personalCurrency,
                );
              }

              final origNotes = exp['notes'] as String?;
              final String? preservedNotes = spaceCurrency != personalCurrency
                  ? (origNotes != null && origNotes.isNotEmpty
                      ? 'Paid in $spaceCurrency ${myShare.toStringAsFixed(2)}\n$origNotes'
                      : 'Paid in $spaceCurrency ${myShare.toStringAsFixed(2)}')
                  : origNotes;

              await _supabase.from('expenses').insert({
                'title': '$title ($spaceName)',
                'amount': convertedShare,
                'category': category,
                'date': date,
                'household_id': personalHhId,
                'paid_by': <String, dynamic>{user.id: convertedShare},
                'splits': <String, dynamic>{},
                'split_type': 'none',
                'is_settled': true,
                if (preservedNotes != null) 'notes': preservedNotes,
              });

              // If this was exclusively this user's expense (no other members in splits or paid_by),
              // remove it from the space so it solely lives in Personal without duplicating.
              final otherSplits = Map<String, dynamic>.from(splits)..remove(user.id);
              final otherPaid = Map<String, dynamic>.from(paidBy)..remove(user.id);
              if (otherSplits.isEmpty && otherPaid.isEmpty) {
                final expId = exp['id'] as String?;
                if (expId != null) {
                  try {
                    await _supabase.from('expenses').delete().eq('id', expId);
                  } catch (_) {}
                }
              }
            }
          }
        }
      }

      // Check remaining members other than this user
      final otherMembers = await _supabase
          .from('household_members')
          .select('user_id')
          .eq('household_id', householdId)
          .neq('user_id', user.id);

      if (otherMembers.isEmpty) {
        // Last member leaving: delete child tables while user is still authenticated as member!
        try {
          await _supabase.from('expenses').delete().eq('household_id', householdId);
        } catch (_) {}
        try {
          await _supabase.from('settlements').delete().eq('household_id', householdId);
        } catch (_) {}
        try {
          await _supabase.from('chores').delete().eq('household_id', householdId);
        } catch (_) {}
        try {
          await _supabase.from('household_invites').delete().eq('household_id', householdId);
        } catch (_) {}
        try {
          await _supabase.from('space_messages').delete().eq('household_id', householdId);
        } catch (_) {}
      }

      // Remove membership
      await _supabase
          .from('household_members')
          .delete()
          .eq('household_id', householdId)
          .eq('user_id', user.id);

      if (otherMembers.isEmpty) {
        try {
          await _supabase.from('households').delete().eq('id', householdId);
        } catch (_) {}
      }

      // Update active household if needed
      final profile = await _supabase
          .from('profiles')
          .select('active_household_id')
          .eq('id', user.id)
          .single();

      if (profile['active_household_id'] == householdId) {
        final otherMemberships = await _supabase
            .from('household_members')
            .select('household_id')
            .eq('user_id', user.id)
            .limit(1);
        final newActive = otherMemberships.isNotEmpty
            ? otherMemberships.first['household_id']
            : null;

        await _supabase
            .from('profiles')
            .update({'active_household_id': newActive})
            .eq('id', user.id);
      }

      ExpenseCacheManager.removeHouseholdExpenses(householdId);
      DashboardRepositoryImpl.clearCache(householdId);
      BudgetService.clearHouseholdCache(householdId);
    } on PostgrestException catch (e) {
      throw ServerException(message: e.message);
    } catch (e) {
      if (e is ServerException) rethrow;
      throw ServerException(message: e.toString());
    }
  }

  @override
  Future<List<HouseholdMemberModel>> getHouseholdMembers(
    String householdId,
  ) async {
    try {
      final members = await _supabase
          .from('household_members')
          .select('user_id, role, joined_at, profiles(id, display_name, email, photo_url)')
          .eq('household_id', householdId);

      String? createdBy;
      try {
        final hh = await _supabase
            .from('households')
            .select('created_by')
            .eq('id', householdId)
            .maybeSingle();
        createdBy = hh?['created_by']?.toString();
      } catch (_) {}

      return members.map((m) {
        final map = Map<String, dynamic>.from(m);
        final uid = map['user_id']?.toString() ?? '';
        if (createdBy != null && uid == createdBy) {
          map['role'] = 'admin';
        }
        return HouseholdMemberModel.fromSupabase(map);
      }).toList();
    } on PostgrestException catch (e) {
      throw ServerException(message: e.message);
    } catch (e) {
      if (e is ServerException) rethrow;
      throw ServerException(message: e.toString());
    }
  }

  @override
  Future<void> setActiveHousehold(String householdId) async {
    final user = _supabase.auth.currentUser;
    if (user == null) {
      throw const AuthException(message: 'User not authenticated');
    }

    try {
      await _supabase
          .from('profiles')
          .update({'active_household_id': householdId})
          .eq('id', user.id);
    } on PostgrestException catch (e) {
      throw ServerException(message: e.message);
    } catch (e) {
      if (e is ServerException) rethrow;
      throw ServerException(message: e.toString());
    }
  }

  @override
  Stream<HouseholdModel> watchHousehold(String householdId) {
    final controller = StreamController<HouseholdModel>();

    Future<void> fetch() async {
      try {
        final data = await _supabase
            .from('households')
            .select()
            .eq('id', householdId)
            .single();

        // Also fetch members to populate the model
        final membersData = await _supabase
            .from('household_members')
            .select('user_id, role')
            .eq('household_id', householdId);
        final memberIds = membersData
            .map((m) => m['user_id'] as String)
            .toList();
        final roles = {
          for (var m in membersData)
            m['user_id'] as String: m['role'] as String,
        };

        if (!controller.isClosed) {
          controller.add(
            HouseholdModel.fromSupabase(
              data,
              memberIds: memberIds,
              roles: roles,
            ),
          );
        }
      } on PostgrestException catch (e) {
        throw ServerException(message: e.message);
      } catch (e) {
        if (!controller.isClosed) {
          controller.addError(ServerException(message: e.toString()));
        }
      }
    }

    fetch();

    final channel = _supabase
        .channel('household-$householdId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'households',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'id',
            value: householdId,
          ),
          callback: (payload) => fetch(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'household_members',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'household_id',
            value: householdId,
          ),
          callback: (payload) => fetch(),
        )
        .subscribe();

    controller.onCancel = () => _supabase.removeChannel(channel);

    return controller.stream;
  }

  @override
  Future<List<HouseholdModel>> getUserHouseholds() async {
    final user = _supabase.auth.currentUser;
    if (user == null) {
      throw const AuthException(message: 'User not authenticated');
    }

    try {
      final memberships = await _supabase
          .from('household_members')
          .select('household_id, role, joined_at')
          .eq('user_id', user.id);

      if (memberships.isEmpty) return [];

      final joinedAtByHousehold = <String, DateTime>{};
      for (final m in memberships) {
        final hid = m['household_id']?.toString() ?? '';
        final jStr = m['joined_at']?.toString();
        if (hid.isNotEmpty && jStr != null && jStr.isNotEmpty) {
          final dt = DateTime.tryParse(jStr);
          if (dt != null) joinedAtByHousehold[hid] = dt;
        }
      }

      final ids = memberships.map((m) => m['household_id'] as String).toList();
      final householdsData = await _supabase
          .from('households')
          .select()
          .inFilter('id', ids);

      // Fetch all members & roles for these households
      List<dynamic> allMembers = [];
      try {
        allMembers = await _supabase
            .from('household_members')
            .select('household_id, user_id, role')
            .inFilter('household_id', ids);
      } catch (_) {}

      final membersByHousehold = <String, List<String>>{};
      final rolesByHousehold = <String, Map<String, String>>{};
      for (final m in allMembers) {
        if (m is Map) {
          final hid = m['household_id']?.toString() ?? '';
          final uid = m['user_id']?.toString() ?? '';
          final r = (m['role']?.toString() ?? 'member').toLowerCase();
          if (hid.isNotEmpty && uid.isNotEmpty) {
            (membersByHousehold[hid] ??= []).add(uid);
            (rolesByHousehold[hid] ??= {})[uid] = r;
          }
        }
      }

      final list = householdsData.map((h) {
        final hid = h['id'] as String;
        final createdBy = (h['created_by'] as String? ?? '').trim();
        final hRoles = Map<String, String>.from(rolesByHousehold[hid] ?? {});
        if (createdBy.isNotEmpty) {
          hRoles[createdBy] = 'admin';
        }
        final hMembers = membersByHousehold[hid] ?? [user.id];
        if (createdBy.isNotEmpty && !hMembers.contains(createdBy)) {
          hMembers.add(createdBy);
        }
        return HouseholdModel.fromSupabase(
          h,
          memberIds: hMembers,
          roles: hRoles,
          joinedAt: joinedAtByHousehold[hid],
        );
      }).toList();
      list.sort((a, b) {
        if (a.isPersonal && !b.isPersonal) return -1;
        if (!a.isPersonal && b.isPersonal) return 1;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
      return list;
    } on PostgrestException catch (e) {
      throw ServerException(message: e.message);
    } catch (e) {
      if (e is ServerException) rethrow;
      throw ServerException(message: e.toString());
    }
  }
}
