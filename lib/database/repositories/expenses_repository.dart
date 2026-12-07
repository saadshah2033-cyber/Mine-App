import '../../models/transaction.dart';
import 'base_repository.dart';

class ExpensesRepository extends BaseRepository<MoneyTxn> {
  @override
  String get table => 'transactions';
  @override
  String get defaultOrder => 'txn_date DESC, id DESC';
  @override
  MoneyTxn fromMap(Map<String, Object?> map) => MoneyTxn.fromMap(map);
}
