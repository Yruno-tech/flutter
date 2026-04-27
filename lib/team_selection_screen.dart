import 'package:flutter/material.dart';
import 'database_helper.dart';

class TeamSelectionScreen extends StatefulWidget {
  @override
  _TeamSelectionScreenState createState() => _TeamSelectionScreenState();
}

class _TeamSelectionScreenState extends State<TeamSelectionScreen> {
  List<Map<String, dynamic>> capturados = [];
  List<int> equipoSeleccionado = [];

  @override
  void initState() {
    super.initState();
    cargarCapturados();
  }

  Future<void> cargarCapturados() async {
    final pokedex = await DatabaseHelper.instance.getPokedex();
    final capturadosList = pokedex.where((p) => p['captured'] == 1).toList();
    setState(() {
      capturados = capturadosList;
    });
  }

  void togglePokemon(int id) {
    setState(() {
      if (equipoSeleccionado.contains(id)) {
        equipoSeleccionado.remove(id);
      } else {
        if (equipoSeleccionado.length < 3) {
          equipoSeleccionado.add(id);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Máximo 3 pokémon por equipo')),
          );
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Seleccionar Equipo (${equipoSeleccionado.length}/3)'),
      ),
      body: capturados.isEmpty
          ? Center(
              child: Text('No tienes pokémon capturados.\nCaptura algunos en la Pokedex primero.'),
            )
          : Column(
              children: [
                Expanded(
                  child: ListView.builder(
                    itemCount: capturados.length,
                    itemBuilder: (context, index) {
                      final pokemon = capturados[index];
                      final isSelected = equipoSeleccionado.contains(pokemon['id']);

                      return Card(
                        margin: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        color: isSelected ? Colors.blue[100] : Colors.white,
                        child: ListTile(
                          leading: Checkbox(
                            value: isSelected,
                            onChanged: (value) {
                              togglePokemon(pokemon['id']);
                            },
                          ),
                          title: Text(
                            '#${pokemon['id'].toString().padLeft(3, '0')} ${pokemon['name']}',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                            '${pokemon['type']} - Rareza: ${pokemon['rareza']}',
                          ),
                          trailing: isSelected
                              ? Icon(Icons.check_circle, color: Colors.blue)
                              : null,
                          onTap: () {
                            togglePokemon(pokemon['id']);
                          },
                        ),
                      );
                    },
                  ),
                ),
                Padding(
                  padding: EdgeInsets.all(16),
                  child: SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: equipoSeleccionado.length == 3
                          ? () {
                              Navigator.pop(context, equipoSeleccionado);
                            }
                          : null,
                      style: ElevatedButton.styleFrom(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        backgroundColor: Colors.green,
                      ),
                      child: Text(
                        'Confirmar Equipo (${equipoSeleccionado.length}/3)',
                        style: TextStyle(fontSize: 16),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
