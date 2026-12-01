import 'database.dart';
import 'lichess_api.dart';
import 'modelli.dart';

/// Gestisce il puzzle del giorno e il suo storico (RF3–RF6).
///
/// Unisce le due fonti di dati: il database locale e le API di Lichess.
class PuzzleRepository {
  PuzzleRepository({required LichessApi api, required ArroccoDatabase database})
      : _api = api,
        _database = database;

  final LichessApi _api;
  final ArroccoDatabase _database;

  /// Puzzle del giorno attuale. La fonte di verità è Lichess:
  /// - se il puzzle servito è già nel database, si restituisce quello con il suo esito;
  /// - se è nuovo, si salva con la data di oggi. Un puzzle diverso già salvato con la
  ///   data di oggi era stato scaricato prima che Lichess pubblicasse il nuovo: apparteneva
  ///   a ieri e viene spostato a ieri, così storico e serie restano corretti.
  /// Senza rete si usa il puzzle già salvato per oggi, se c'è.
  Future<Puzzle> puzzleDiOggi() async {
    final adesso = DateTime.now();
    final oggi = giornoDi(adesso);
    try {
      final scaricato = await _api.getPuzzleDelGiorno(oggi);
      final esistente = await _database.puzzlePerId(scaricato.id);
      if (esistente != null) return esistente;

      final scaricatoTroppoPresto = await _database.puzzleDelGiorno(oggi);
      if (scaricatoTroppoPresto != null) {
        final ieri = giornoDi(adesso.subtract(const Duration(days: 1)));
        await _database.spostaGiorno(scaricatoTroppoPresto.id, ieri);
      }
      await _database.inserisciPuzzle(scaricato);
      return await _database.puzzlePerId(scaricato.id) ?? scaricato;
    } catch (_) {
      final salvato = await _database.puzzleDelGiorno(oggi);
      if (salvato != null) return salvato;
      rethrow;
    }
  }

  /// Salva esito ed errori del puzzle.
  Future<void> salvaEsito(Puzzle puzzle) =>
      _database.aggiornaEsito(puzzle.id, puzzle.esito, puzzle.errori);

  /// Tutti i puzzle affrontati, dal più recente (RF6).
  Future<List<Puzzle>> storico() => _database.storicoPuzzle();
}
