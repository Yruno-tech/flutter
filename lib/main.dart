import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:math';
import 'database_helper.dart';
import 'pokedex_screen.dart';
import 'settings_screen.dart';
import 'server_config.dart';
import 'team_selection_screen.dart';

void main() {
  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(home: Home());
  }
}

class Home extends StatefulWidget {
  @override
  _HomeState createState() => _HomeState();
}

class _HomeState extends State<Home> {
  String resultado = "";
  String ultimoPokemonCapturado = "";

  Future pickImage() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.camera);
    if (picked == null) return;

    File image = File(picked.path);
    enviarImagen(image);
  }

  Future enviarImagen(File image) async {
    final serverURL = await ServerConfig.getServerURL();
    var request = http.MultipartRequest(
      'POST',
      Uri.parse('$serverURL/predict'),
    );

    request.files.add(await http.MultipartFile.fromPath('image', image.path));

    var response = await request.send();
    var res = await http.Response.fromStream(response);

    if (res.statusCode == 200) {
      var data = jsonDecode(res.body);
      print('Respuesta del servidor: $data');
      print(
        'Pokémon recibido: ${data['pokemon']} (ID: ${data['id'] ?? 'null'})',
      );

      final pokemon = data;
      final pokemonId = pokemon['id'] != null
          ? int.parse(pokemon['id'].toString())
          : randomId();
      final velocidad = pokemon['velocidad'] != null
          ? int.parse(pokemon['velocidad'].toString())
          : (Random().nextInt(50) + 50);
      final imagePath = image.path;

      await DatabaseHelper.instance.capturePokemon(
        pokemonId,
        pokemon['pokemon'],
        pokemon['tipos'].join(', '),
        pokemon['rareza'] ?? 'desconocida',
        velocidad,
        imagePath,
      );

      setState(() {
        ultimoPokemonCapturado =
            '${pokemon['pokemon']} capturado! (#$pokemonId - Velocidad: $velocidad - Rareza: ${pokemon['rareza'] ?? 'desconocida'})';
      });

      print(
        'Pokémon guardado en BD: ${pokemon['pokemon']} (ID: $pokemonId, Rareza: ${pokemon['rareza'] ?? 'desconocida'})',
      );

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ultimoPokemonCapturado),
          duration: Duration(seconds: 2),
          backgroundColor: Colors.green,
        ),
      );
    } else {
      print('Error en la respuesta: ${res.statusCode} - ${res.body}');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al capturar. Verifica la conexión al servidor.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> obtenerCapturados() async {
    final pokedex = await DatabaseHelper.instance.getPokedex();
    final capturados = pokedex.where((p) => p['captured'] == 1).toList();

    print('Pokémon capturados: ${capturados.length}');
    for (var p in capturados) {
      print('  - ${p['name']} (${p['type']})');
    }
  }

  int randomId() {
    return Random().nextInt(1025) + 1;
  }

  Future iniciarBatalla() async {
    // Primero seleccionar equipo del jugador
    final equipoSeleccionado = await Navigator.push<List<int>>(
      context,
      MaterialPageRoute(builder: (context) => TeamSelectionScreen()),
    );

    if (equipoSeleccionado == null || equipoSeleccionado.isEmpty) {
      return;
    }

    try {
      final serverURL = await ServerConfig.getServerURL();

      // Obtener datos de los pokémon seleccionados del jugador
      final pokedex = await DatabaseHelper.instance.getPokedex();
      final capturados = pokedex.where((p) => p['captured'] == 1).toList();

      final equipoJugador = pokedex
          .where((p) => equipoSeleccionado.contains(p['id']))
          .map(
            (p) => {
              'id': p['id'],
              'pokemon': p['name'],
              'tipos': p['type'].split(', '),
              'vida': Random().nextInt(50) + 60,
              'ataque': Random().nextInt(50) + 50,
              'velocidad': p['velocidad'] ?? (Random().nextInt(50) + 50),
              'rareza': p['rareza'],
            },
          )
          .toList();

      final random = Random();
      final equipoIA = <Map<String, dynamic>>[];
      final disponibles = capturados
          .where((p) => !equipoSeleccionado.contains(p['id']))
          .toList();
      final candidatos = disponibles.isNotEmpty ? disponibles : capturados;

      for (int i = 0; i < 3 && candidatos.isNotEmpty; i++) {
        final index = random.nextInt(candidatos.length);
        final poke = candidatos[index];

        equipoIA.add({
          'id': poke['id'],
          'pokemon': poke['name'],
          'tipos': poke['type'].split(', '),
          'vida': Random().nextInt(50) + 60,
          'ataque': Random().nextInt(50) + 50,
          'velocidad': poke['velocidad'] ?? (Random().nextInt(50) + 50),
          'rareza': poke['rareza'],
        });

        candidatos.removeAt(index);
      }

      print(
        'Equipo del jugador: ${equipoJugador.map((p) => p['pokemon']).toList()}',
      );
      print('Equipo IA: ${equipoIA.map((p) => p['pokemon']).toList()}');

      // Iniciar batalla
      var res = await http.post(
        Uri.parse('$serverURL/battle'),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({"equipo1": equipoJugador, "equipo2": equipoIA}),
      );

      if (res.statusCode != 200) {
        throw Exception('Error en la batalla');
      }

      var data = jsonDecode(res.body);

      setState(() {
        resultado =
            "═══════════════════════════════════════════════════════\n"
            "                    🏆 RESULTADO DE LA BATALLA 🏆\n"
            "═══════════════════════════════════════════════════════\n\n"
            "Ganador: ${data['ganador'].toString().toUpperCase()}\n\n"
            "───────────────────────────────────────────────────────\n"
            "Equipo del Jugador:\n"
            "${equipoJugador.map((p) => '  • ${p['pokemon']}').join('\n')}\n\n"
            "Equipo de la IA:\n"
            "${equipoIA.map((p) => '  • ${p['pokemon']}').join('\n')}\n\n"
            "───────────────────────────────────────────────────────\n"
            "📝 LOG DE LA BATALLA:\n"
            "───────────────────────────────────────────────────────\n"
            "${data['log'].join("\n")}\n\n"
            "═══════════════════════════════════════════════════════";
      });
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
      print('Error en batalla: $e');
    }
  }

  @override
  void initState() {
    super.initState();
    obtenerCapturados();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("Pokemon AI"),
        actions: [
          IconButton(
            icon: Icon(Icons.settings),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => SettingsScreen()),
              );
            },
            tooltip: 'Configuración del servidor',
          ),
        ],
      ),
      body: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              ElevatedButton.icon(
                onPressed: pickImage,
                icon: Icon(Icons.camera_alt),
                label: Text("Capturar"),
              ),
              ElevatedButton.icon(
                onPressed: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => PokedexScreen()),
                  );
                  obtenerCapturados();
                },
                icon: Icon(Icons.collections),
                label: Text("Pokedex"),
              ),
            ],
          ),

          if (ultimoPokemonCapturado.isNotEmpty)
            Padding(
              padding: EdgeInsets.all(12),
              child: Container(
                padding: EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.green[50],
                  border: Border.all(color: Colors.green),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '✓ $ultimoPokemonCapturado',
                  style: TextStyle(
                    color: Colors.green[700],
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),

          Padding(
            padding: EdgeInsets.symmetric(vertical: 16, horizontal: 8),
            child: ElevatedButton.icon(
              onPressed: iniciarBatalla,
              icon: Icon(Icons.sports_kabaddi),
              label: Text("INICIAR BATALLA"),
              style: ElevatedButton.styleFrom(
                padding: EdgeInsets.symmetric(vertical: 16, horizontal: 32),
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
                textStyle: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
          ),

          Expanded(
            child: SingleChildScrollView(
              child: Container(
                padding: EdgeInsets.all(12),
                margin: EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  border: Border.all(color: Colors.grey),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  resultado.isEmpty
                      ? 'Los resultados de la batalla aparecerán aquí...'
                      : resultado,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12,
                    height: 1.6,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
