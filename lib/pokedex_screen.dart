import 'dart:io';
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
        final imagePath = pokemon['imagePath'] as String?;
        return AlertDialog(
          title: Text(
            '#${pokemon['id'].toString().padLeft(3, '0')} ${pokemon['name']}',
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (pokemon['captured'] == 1 &&
                    imagePath != null &&
                    imagePath.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12.0),
                    child: Image.file(
                      File(imagePath),
                      height: 180,
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) => Container(
                        height: 180,
                        color: Colors.grey[200],
                        child: Center(child: Text('Imagen no disponible')),
                      ),
                    ),
                  ),
                Text('Tipo: ${pokemon['type']}'),
                SizedBox(height: 4),
                Text('Rareza: ${pokemon['rareza'] ?? 'desconocida'}'),
                SizedBox(height: 4),
                Text('Velocidad: ${pokemon['velocidad'] ?? '—'}'),
                SizedBox(height: 4),
                Text('Capturado: ${pokemon['captured'] == 1 ? 'Sí' : 'No'}'),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text('Cerrar'),
            ),
          ],
        );
      },
    );
  }

  Future loadPokedex() async {
    final data = await DatabaseHelper.instance.getPokedex();
    setState(() {
      pokedex = data;
      filteredPokedex = data;
    });
    print(
      'Pokedex cargada: ${data.where((p) => p['captured'] == 1).length} capturados de ${data.length} total',
    );
  }

  void filterPokedex(String query) {
    setState(() {
      searchText = query;
      if (query.isEmpty) {
        filteredPokedex = pokedex;
      } else {
        filteredPokedex = pokedex.where((pokemon) {
          final name = pokemon['name'].toString().toLowerCase();
          final type = pokemon['type'].toString().toLowerCase();
          final rareza = (pokemon['rareza'] ?? '').toString().toLowerCase();
          final searchLower = query.toLowerCase();

          return name.contains(searchLower) ||
              type.contains(searchLower) ||
              rareza.contains(searchLower) ||
              pokemon['id'].toString().contains(searchLower);
        }).toList();
      }
    });
  }

  Future resetDatabase() async {
    await DatabaseHelper.instance.resetDatabase();
    await loadPokedex();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          "Pokedex (${pokedex.where((p) => p['captured'] == 1).length}/${pokedex.length})",
        ),
        actions: [
          IconButton(icon: Icon(Icons.refresh), onPressed: loadPokedex),
          IconButton(
            icon: Icon(Icons.delete_forever),
            onPressed: resetDatabase,
            tooltip: 'Reset Database',
          ),
        ],
      ),
      body: Column(
        children: [
          // Barra de búsqueda
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Buscar por nombre, tipo, rareza o número...',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                filled: true,
                fillColor: Colors.white,
              ),
              onChanged: filterPokedex,
            ),
          ),

          // Contador de resultados
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0),
            child: Text(
              'Mostrando ${filteredPokedex.length} pokémon${searchText.isNotEmpty ? ' (filtrados)' : ''}',
              style: TextStyle(fontSize: 14, color: Colors.grey[600]),
            ),
          ),

          // Grid con scrollbar
          Expanded(
            child: Scrollbar(
              controller: _scrollController,
              thumbVisibility: true,
              child: GridView.builder(
                controller: _scrollController,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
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
                      margin: EdgeInsets.all(4),
                      child: Center(
                        child: pokemon['captured'] == 1
                            ? Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    '#${pokemon['id'].toString().padLeft(3, '0')}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.blue[700],
                                    ),
                                  ),
                                  Text(
                                    pokemon['name'],
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                  Text(
                                    pokemon['type'],
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey[700],
                                    ),
                                  ),
                                  Text(
                                    'Rareza: ${pokemon['rareza'] ?? 'desconocida'}',
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: Colors.grey[600],
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              )
                            : Text(
                                "???",
                                style: TextStyle(
                                  fontSize: 16,
                                  color: Colors.grey[400],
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
