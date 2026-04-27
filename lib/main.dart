import 'dart:io';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:audioplayers/audioplayers.dart';

import 'database_helper.dart';
import 'pokedex_screen.dart';
import 'settings_screen.dart';
import 'server_config.dart';
import 'team_selection_screen.dart';
import 'capture_battle_screen.dart';
import 'interactive_battle_screen.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Home(),
    );
  }
}

class Home extends StatefulWidget {
  const Home({Key? key}) : super(key: key);

  @override
  _HomeState createState() => _HomeState();
}

class _HomeState extends State<Home> {
  String resultado = '';
  String ultimoPokemonCapturado = '';
  late final AudioPlayer audioPlayer;

  @override
  void initState() {
    super.initState();
    audioPlayer = AudioPlayer();
  }

  @override
  void dispose() {
    audioPlayer.dispose();
    super.dispose();
  }

  Future<void> pickImage() async {
    final source = await showDialog<ImageSource>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Seleccionar fuente'),
        content: const Text('¿Quieres usar la cámara o la galería?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(ImageSource.camera),
            child: const Text('Cámara'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(ImageSource.gallery),
            child: const Text('Galería'),
          ),
        ],
      ),
    );

    if (source == null) return;

    final pickedFile = await ImagePicker().pickImage(source: source);
    if (pickedFile == null) return;

    if (!mounted) return;
    await enviarImagen(File(pickedFile.path));
  }

  Future<void> enviarImagen(File image) async {
    setState(() {
      resultado = 'Enviando imagen al servidor...';
    });

    try {
      final serverURL = await ServerConfig.getServerURL();
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$serverURL/predict'),
      );
      request.files.add(await http.MultipartFile.fromPath('image', image.path));

      final response = await request.send();
      final responseBody = await response.stream.bytesToString();

      if (response.statusCode != 200) {
        if (!mounted) return;
        setState(() {
          resultado = 'Error en el servidor (${response.statusCode}). Intenta de nuevo.';
        });
        return;
      }

      final data = jsonDecode(responseBody) as Map<String, dynamic>;
      final pokemonId = data['id'] is int ? data['id'] as int : int.tryParse('${data['id']}') ?? 0;
      final pokemonName = data['pokemon']?.toString() ?? 'Desconocido';
      final tipos = data['tipos']?.toString() ?? '—';
      final rareza = data['rareza']?.toString() ?? 'normal';
      final ataque = data['ataque'] is int ? data['ataque'] as int : int.tryParse('${data['ataque']}') ?? 50;
      final velocidad = data['velocidad'] is int ? data['velocidad'] as int : int.tryParse('${data['velocidad']}') ?? (Random().nextInt(50) + 50);

      final spriteUrl = 'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/$pokemonId.png';
      final pokemonSalvaje = {
        'pokemon': pokemonName,
        'id': pokemonId,
        'tipos': tipos,
        'rareza': rareza,
        'vida': data['vida'] is int ? data['vida'] as int : 100,
        'vidaMax': data['vida'] is int ? data['vida'] as int : 100,
        'ataque': ataque,
        'velocidad': velocidad,
        'spriteUrl': spriteUrl,
      };

      if (!mounted) return;
      final capturado = await Navigator.of(context).push<bool?>(
        MaterialPageRoute(
          builder: (context) => CaptureBattleScreen(
            pokemonSalvaje: pokemonSalvaje,
            pokemonId: pokemonId,
          ),
        ),
      );

      if (!mounted) return;
      if (capturado == true) {
        await DatabaseHelper.instance.capturePokemonConSprite(
          pokemonId,
          pokemonName,
          tipos,
          rareza,
          velocidad,
          data['vida'] is int ? data['vida'] as int : 100,
          ataque,
          image.path,
          spriteUrl,
        );
        setState(() {
          ultimoPokemonCapturado = pokemonName;
          resultado = '¡Pokémon capturado: $pokemonName (ID: $pokemonId)!';
        });
      } else {
        setState(() {
          resultado = '¡$pokemonName se escapó!';
        });
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        resultado = 'Error: $error';
      });
    }
  }

  Future<void> iniciarBatalla() async {
    if (!mounted) return;

    final selection = await Navigator.of(context).push<List<int>?>(
      MaterialPageRoute(builder: (context) => TeamSelectionScreen()),
    );

    if (selection == null || selection.isEmpty) return;

    final pokedex = await DatabaseHelper.instance.getPokedex();
    final capturados = pokedex.where((p) => p['captured'] == 1).toList();

    final equipoJugadorMaps = capturados
        .where((p) => selection.contains(p['id']))
        .map((pokemon) => {
              'id': pokemon['id'],
              'pokemon': pokemon['name'],
              'vida': pokemon['vida'] ?? 100,
              'vidaMax': pokemon['vida'] ?? 100,
              'ataque': pokemon['ataque'] ?? 50,
              'velocidad': pokemon['velocidad'] ?? 50,
              'spriteUrl': pokemon['spriteUrl'] ??
                  'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/${pokemon['id']}.png',
            })
        .toList();

    final equipoIAMaps = capturados
        .where((p) => !selection.contains(p['id']))
        .take(3)
        .map((pokemon) => {
              'id': pokemon['id'],
              'pokemon': pokemon['name'],
              'vida': pokemon['vida'] ?? 100,
              'vidaMax': pokemon['vida'] ?? 100,
              'ataque': pokemon['ataque'] ?? 50,
              'velocidad': pokemon['velocidad'] ?? 50,
              'spriteUrl': pokemon['spriteUrl'] ??
                  'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/${pokemon['id']}.png',
            })
        .toList();

    if (equipoJugadorMaps.isEmpty) {
      setState(() {
        resultado = 'No se pudo formar tu equipo para iniciar la batalla.';
      });
      return;
    }

    final equipoIAFinal = equipoIAMaps.isEmpty
        ? equipoJugadorMaps
            .take(3)
            .map((pokemon) => {
                  'id': pokemon['id'],
                  'pokemon': pokemon['pokemon'],
                  'vida': pokemon['vida'] ?? 100,
                  'vidaMax': pokemon['vida'] ?? 100,
                  'ataque': min(100, (pokemon['ataque'] as int) + 15),
                  'velocidad': min(100, (pokemon['velocidad'] as int) + 10),
                  'spriteUrl': pokemon['spriteUrl'],
                })
            .toList()
        : equipoIAMaps;

    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => InteractiveBattleScreen(
          equipoJugador: equipoJugadorMaps,
          equipoIA: equipoIAFinal,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pokémon AI'),
        backgroundColor: Colors.red,
        elevation: 0,
      ),
      body: Column(
        children: [
          Container(
            color: Colors.red[50],
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                ElevatedButton.icon(
                  onPressed: pickImage,
                  icon: const Icon(Icons.camera),
                  label: const Text('Capturar'),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 24),
                    backgroundColor: Colors.blue,
                    foregroundColor: Colors.white,
                    textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (context) => PokedexScreen()),
                    );
                  },
                  icon: const Icon(Icons.book),
                  label: const Text('Pokedex'),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 24),
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (context) => SettingsScreen()),
                    );
                  },
                  icon: const Icon(Icons.settings),
                  label: const Text('Configuración'),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 24),
                    backgroundColor: Colors.grey,
                    foregroundColor: Colors.white,
                    textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
          Container(
            color: Colors.red,
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: iniciarBatalla,
              icon: const Icon(Icons.sports_kabaddi),
              label: const Text('INICIAR BATALLA'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 32),
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
                textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              child: Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  border: Border.all(color: Colors.grey),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  resultado.isEmpty
                      ? 'Los resultados de la batalla aparecerán aquí...'
                      : resultado,
                  style: const TextStyle(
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
