import '../repositories/rental_repository.dart';

class RentalProvider {
  RentalProvider({RentalRepository? repository})
    : repository = repository ?? RentalRepository();
  final RentalRepository repository;
}
