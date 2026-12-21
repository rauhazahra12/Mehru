import '../models/outfit.dart';
import '../repositories/inventory_repository.dart';
import '../services/image_storage_service.dart';

class InventoryProvider {
  InventoryProvider({
    InventoryRepository? repository,
    ImageStorageService? images,
  }) : repository = repository ?? InventoryRepository(),
       images = images ?? AuthenticatedImageStorage();

  final InventoryRepository repository;
  final ImageStorageService images;

  Stream<List<Outfit>> watch(String uid) => repository.watch(uid);
}
