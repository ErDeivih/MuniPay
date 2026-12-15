import '../data/api_repository.dart';
import '../data/muni_repository.dart';

export '../data/muni_repository.dart';

/// Instancia única del repositorio que usan las pantallas.
final MuniRepository repositorio = ApiMuniRepository();
