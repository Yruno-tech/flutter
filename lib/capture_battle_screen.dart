import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart';

import 'database_helper.dart';
import 'interactive_battle_screen.dart';

class CaptureBattleScreen extends StatefulWidget {
  final Map<String, dynamic> pokemonSalvaje;
  final int pokemonId;
  final bool isCaptureAttempt;

  CaptureBattleScreen({required this.pokemonSalvaje, required this.pokemonId, this.isCaptureAttempt = false});

  @override
  _CaptureBattleScreenState createState() => _CaptureBattleScreenState();
}

class _CaptureBattleScreenState extends State<CaptureBattleScreen>
    with SingleTickerProviderStateMixin {
  late int vidaEnemigo;
  late int vidaMaxima;
  bool capturando = false;
  bool capturado = false;
  bool ballThrown = false;
  bool hasTeam = false;
  String mensaje = '';
  late final AudioPlayer musicPlayer;
  late final AudioPlayer effectPlayer;
  late final AnimationController animController;

  @override
  void initState() {
    super.initState();
    vidaMaxima = (widget.pokemonSalvaje['vida'] ?? 100).toInt();
    vidaEnemigo = vidaMaxima;
    musicPlayer = AudioPlayer();
    effectPlayer = AudioPlayer();
    animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();

    musicPlayer.setReleaseMode(ReleaseMode.loop);
    musicPlayer.play(AssetSource('sounds/Battle_music_capture.mp3'), volume: 0.5);
    _checkCapturedPokemon();
  }

  Future<void> _checkCapturedPokemon() async {
    final pokedex = await DatabaseHelper.instance.getPokedex();
    if (!mounted) return;
    setState(() {
      hasTeam = pokedex.any((p) => p['captured'] == 1);
    });
  }

  void debilitarPokemon() {
    if (!hasTeam || vidaEnemigo <= 0) return;
    setState(() {
      vidaEnemigo = (vidaEnemigo / 4).toInt();
      if (vidaEnemigo < 0) vidaEnemigo = 0;
      mensaje = 'Pokémon debilitado. Vida: $vidaEnemigo / $vidaMaxima';
    });
  }

  Future<void> lanzarPokebola() async {
    if (ballThrown || capturando) return;
    setState(() {
      capturando = true;
      ballThrown = true;
      mensaje = 'Lanzando Pokébola...';
    });

    await effectPlayer.play(AssetSource('sounds/Pokeball_wooble.mp3'), volume: 0.8);
    await Future.delayed(const Duration(milliseconds: 500));
    await effectPlayer.play(AssetSource('sounds/Catching_Pokemon.mp3'), volume: 0.7);
    await Future.delayed(const Duration(seconds: 2));

    int probabilidadBase = 50;
    final rareza = widget.pokemonSalvaje['rareza']?.toString().toLowerCase();
    if (rareza == 'pseudo-legendario') {
      probabilidadBase = 30;
    } else if (rareza == 'legendario') {
      probabilidadBase = 10;
    }

    int bonusVida = ((vidaMaxima - vidaEnemigo) / vidaMaxima * 50).toInt();
    int probabilidadFinal = (probabilidadBase + bonusVida).clamp(0, 100);

    final exito = Random().nextInt(100) < probabilidadFinal;

    setState(() {
      capturando = false;
      capturado = exito;
      mensaje = exito
          ? '¡${widget.pokemonSalvaje['pokemon']} capturado!'
          : '¡Escapó! (Probabilidad: $probabilidadFinal%)';
    });

    if (exito) {
      await effectPlayer.play(AssetSource('sounds/Pokemon_caught.mp3'), volume: 0.8);
      await Future.delayed(const Duration(milliseconds: 800));
      if (!mounted) return;
      Navigator.of(context).pop(true);
      return;
    }

    await effectPlayer.play(AssetSource('sounds/Pokemon_return.mp3'), volume: 0.7);

    if (!hasTeam) {
      await Future.delayed(const Duration(milliseconds: 800));
      if (!mounted) return;
      Navigator.of(context).pop(false);
      return;
    }

    await Future.delayed(const Duration(milliseconds: 1200));
    if (!mounted) return;
    await musicPlayer.stop();
    await iniciarBatalla();
    if (!mounted) return;
    Navigator.of(context).pop(false);
  }

  Future<void> iniciarBatalla() async {
    final pokedex = await DatabaseHelper.instance.getPokedex();
    final equipoJugador = pokedex
        .where((p) => p['captured'] == 1)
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

    if (equipoJugador.isEmpty) return;

    final equipoIA = [
      {
        'id': widget.pokemonId,
        'pokemon': widget.pokemonSalvaje['pokemon'],
        'vida': vidaEnemigo,
        'vidaMax': vidaMaxima,
        'ataque': widget.pokemonSalvaje['ataque'] ?? 50,
        'velocidad': widget.pokemonSalvaje['velocidad'] ?? 50,
        'spriteUrl': widget.pokemonSalvaje['spriteUrl'] ??
            'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/${widget.pokemonId}.png',
      }
    ];

    if (!mounted) return;
    await musicPlayer.stop(); // Detener música de captura
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => InteractiveBattleScreen(
          equipoJugador: equipoJugador,
          equipoIA: equipoIA,
          isCaptureMode: true,
        ),
      ),
    );
  }

  Widget buildPokeballAnimation() {
    return ScaleTransition(
      scale: Tween<double>(begin: 1.0, end: 1.25).animate(
        CurvedAnimation(parent: animController, curve: Curves.easeInOut),
      ),
      child: RotationTransition(
        turns: animController,
        child: Container(
          width: 80,
          height: 80,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              colors: [Colors.red, Colors.redAccent],
              begin: Alignment.topCenter,
              end: Alignment.center,
            ),
            border: Border.all(color: Colors.black, width: 4),
          ),
          child: Center(
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
                border: Border.all(color: Colors.black, width: 4),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Capturar Pok�mon')),
      body: Column(
        children: [
          Expanded(
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    widget.pokemonSalvaje['pokemon']?.toString() ?? 'Desconocido',
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      Image.network(
                        widget.pokemonSalvaje['spriteUrl'] ??
                            'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/${widget.pokemonId}.png',
                        height: 160,
                        errorBuilder: (context, error, stackTrace) => Container(
                          height: 160,
                          width: 160,
                          color: Colors.grey[200],
                        ),
                      ),
                      if (capturando) buildPokeballAnimation(),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text('Rareza: ${widget.pokemonSalvaje['rareza'] ?? 'desconocida'}'),
                  const SizedBox(height: 16),
                  Text('Vida: $vidaEnemigo / $vidaMaxima'),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: vidaEnemigo / vidaMaxima,
                      minHeight: 20,
                      backgroundColor: Colors.red[200],
                      valueColor: const AlwaysStoppedAnimation<Color>(Colors.green),
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (mensaje.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: capturado ? Colors.green[100] : Colors.orange[100],
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        mensaje,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        textAlign: TextAlign.center,
                      ),
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                if (!capturado) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      ElevatedButton(
                        onPressed: (vidaEnemigo > 0 && hasTeam) ? debilitarPokemon : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                        ),
                        child: const Text('Debilitar'),
                      ),
                      ElevatedButton(
                        onPressed: capturando ? null : lanzarPokebola,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                        ),
                        child: capturando
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                ),
                              )
                            : const Text('Lanzar Pokébola'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: (!capturando && ballThrown && hasTeam) ? iniciarBatalla : null,
                    icon: const Icon(Icons.sports_martial_arts),
                    label: const Text('Iniciar batalla'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.deepPurple,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(48),
                    ),
                  ),
                ] else ...[
                  ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(48),
                    ),
                    child: const Text('Continuar'),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    animController.dispose();
    musicPlayer.dispose();
    effectPlayer.dispose();
    super.dispose();
  }
}
