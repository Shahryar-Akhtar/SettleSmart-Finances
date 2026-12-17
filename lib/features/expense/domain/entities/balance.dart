import 'package:equatable/equatable.dart';

class Balance extends Equatable {
  final String fromUserId;
  final String fromUserName;
  final String toUserId;
  final String toUserName;
  final double amount;

  const Balance({
    required this.fromUserId,
    required this.fromUserName,
    required this.toUserId,
    required this.toUserName,
    required this.amount,
  });

  @override
  List<Object?> get props => [
        fromUserId,
        fromUserName,
        toUserId,
        toUserName,
        amount,
      ];
}
