import 'package:flutter/material.dart';
import 'database_helper.dart';

class PokedexScreen extends StatefulWidget {
  @override
  _PokedexScreenState createState() => _PokedexScreenState();
}

class _PokedexScreenState extends State<PokedexScreen> {
  List<Map<String, dynamic>> pokedex = [];
  List<Map<String, dynamic>> filteredPokedex = [];
  String searchText = '';
  bool showOnlyCaptured = false;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    loadPokedex();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void showPokemonDetail(Map<String, dynamic> pokemon) {
    showDialog(
      context: context,
      builder: (context) {
        final spriteUrl = pokemon['spriteUrl'] as String?;
        final fallbackSprite =
            'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/${pokemon['id']}.png';
        return AlertDialog(
          title: Text(
            '#${pokemon['id'].toString().padLeft(3, '0')} ${pokemon['name']}',
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (pokemon['captured'] == 1)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12.0),
                    child: Image.network(
                      spriteUrl ?? fallbackSprite,
                      height: 180,
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) => Container(
                        height: 180,
                        color: Colors.grey[200],
                        child: const Center(
                          child: Text('Sprite no disponible'),
                        ),
                      ),
                    ),
                  ),
                Text('Tipo: ${pokemon['type']}'),
                const SizedBox(height: 4),
                Text('Rareza: ${pokemon['rareza'] ?? 'desconocida'}'),
                const SizedBox(height: 4),
                Text('Vida: ${pokemon['vida'] ?? '—'}'),
                const SizedBox(height: 4),
                Text('Ataque: ${pokemon['ataque'] ?? '—'}'),
                const SizedBox(height: 4),
                Text('Velocidad: ${pokemon['velocidad'] ?? '—'}'),
                const SizedBox(height: 4),
                Text('Capturado: ${pokemon['captured'] == 1 ? 'Sí' : 'No'}'),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cerrar'),
            ),
          ],
        );
      },
    );
  }

  Future<void> loadPokedex() async {
    final data = await DatabaseHelper.instance.getPokedex();
    setState(() {
      pokedex = data;
    });
    filterPokedex(searchText);
  }

  void filterPokedex(String query) {
    setState(() {
      searchText = query;
      filteredPokedex = pokedex.where((pokemon) {
        if (showOnlyCaptured && pokemon['captured'] != 1) return false;

        if (query.isEmpty) return true;

        final name = pokemon['name'].toString().toLowerCase();
        final type = pokemon['type'].toString().toLowerCase();
        final rareza = (pokemon['rareza'] ?? '').toString().toLowerCase();
        final searchLower = query.toLowerCase();

        return name.contains(searchLower) ||
            type.contains(searchLower) ||
            rareza.contains(searchLower) ||
            pokemon['id'].toString().contains(searchLower);
      }).toList();
    });
  }

  Future<void> resetDatabase() async {
    await DatabaseHelper.instance.resetDatabase();
    await loadPokedex();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Pokedex (${pokedex.where((p) => p['captured'] == 1).length}/${pokedex.length})',
        ),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: loadPokedex),
          IconButton(
            icon: const Icon(Icons.delete_forever),
            onPressed: resetDatabase,
            tooltip: 'Reset Database',
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Buscar por nombre, tipo, rareza o número...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                filled: true,
                fillColor: Colors.white,
              ),
              onChanged: filterPokedex,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0),
            child: Row(
              children: [
                FilterChip(
                  label: const Text('Solo capturados'),
                  selected: showOnlyCaptured,
                  onSelected: (selected) {
                    setState(() {
                      showOnlyCaptured = selected;
                    });
                    filterPokedex(searchText);
                  },
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Mostrando ${filteredPokedex.length} pokémon${searchText.isNotEmpty ? ' (filtrados)' : ''}',
                    style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Scrollbar(
              controller: _scrollController,
              thumbVisibility: true,
              child: GridView.builder(
                controller: _scrollController,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  childAspectRatio: 0.8,
                ),
                itemCount: filteredPokedex.length,
                itemBuilder: (context, index) {
                  final pokemon = filteredPokedex[index];

                  return InkWell(
                    onTap: pokemon['captured'] == 1
                        ? () => showPokemonDetail(pokemon)
                        : null,
                    child: Card(
                      margin: const EdgeInsets.all(4),
                      child: pokemon['captured'] == 1
                          ? Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: Image.network(
                                    pokemon['spriteUrl'] ??
                                        'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/${pokemon['id']}.png',
                                    fit: BoxFit.contain,
                                    errorBuilder:
                                        (context, error, stackTrace) =>
                                            Container(color: Colors.grey[200]),
                                  ),
                                ),
                                Text(
                                  pokemon['name'],
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                Text(
                                  'Rareza: ${pokemon['rareza'] ?? 'desconocida'}',
                                  style: const TextStyle(
                                    fontSize: 9,
                                    color: Colors.grey,
                                  ),
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 4),
                              ],
                            )
                          : const Center(
                              child: Text(
                                '???',
                                style: TextStyle(
                                  fontSize: 16,
                                  color: Colors.grey,
                                ),
                              ),
                            ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
