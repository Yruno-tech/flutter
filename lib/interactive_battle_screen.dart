import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart';
import 'dart:math';
import 'database_helper.dart';

class InteractiveBattleScreen extends StatefulWidget {
  final List<Map<String, dynamic>> equipoJugador;
  final List<Map<String, dynamic>> equipoIA;
  final bool isCaptureMode;

  InteractiveBattleScreen({
    required this.equipoJugador,
    required this.equipoIA,
    this.isCaptureMode = false,
  });

  @override
  _InteractiveBattleScreenState createState() =>
      _InteractiveBattleScreenState();
}

class _InteractiveBattleScreenState extends State<InteractiveBattleScreen> {
  int indexActualJugador = 0;
  int indexActualIA = 0;
  bool turnoJugador = true;
  String mensajeBatalla = '�Comienza la batalla!';
  bool batallaTermino = false;
  late final AudioPlayer musicPlayer;
  late final AudioPlayer effectPlayer;

  Map<String, dynamic>? get pokemonActualJugador =>
      indexActualJugador < widget.equipoJugador.length
      ? widget.equipoJugador[indexActualJugador]
      : null;
  Map<String, dynamic>? get pokemonActualIA =>
      indexActualIA < widget.equipoIA.length
      ? widget.equipoIA[indexActualIA]
      : null;

  @override
  void initState() {
    super.initState();
    musicPlayer = AudioPlayer();
    effectPlayer = AudioPlayer();
    musicPlayer.setReleaseMode(ReleaseMode.loop);
    musicPlayer.stop(); // Detener cualquier música anterior
    musicPlayer.play(
      AssetSource('sounds/Battle_music_intro.mp3'),
      volume: 0.45,
    );

    final velocidadJugador = widget.equipoJugador.isNotEmpty
        ? widget.equipoJugador[0]['velocidad'] ?? 0
        : 0;
    final velocidadIA = widget.equipoIA.isNotEmpty
        ? widget.equipoIA[0]['velocidad'] ?? 0
        : 0;
    turnoJugador = velocidadJugador >= velocidadIA;
    mensajeBatalla = turnoJugador
        ? '¡Tu turno! Usa atacar o cambiar equipo.'
        : 'La IA ataca primero...';

    if (!turnoJugador) {
      Future.delayed(const Duration(seconds: 1), () {
        if (mounted) ataqueIA();
      });
    }
  }

  Future<void> playEffect(String asset) async {
    await effectPlayer.play(AssetSource(asset), volume: 0.8);
  }

  int _calculateDamage(
    Map<String, dynamic> atacante,
    Map<String, dynamic> defensor,
  ) {
    final int ataque = atacante['ataque'] is int
        ? atacante['ataque'] as int
        : 50;
    final int velocidad = atacante['velocidad'] is int
        ? atacante['velocidad'] as int
        : 50;
    final int velocidadDef = defensor['velocidad'] is int
        ? defensor['velocidad'] as int
        : 50;

    final velocidadBonus = velocidad / 20;
    final velocidadDiff = (velocidad - velocidadDef) / 100;
    final multiplier = (0.9 + velocidadDiff).clamp(0.75, 1.25);
    final randomFactor = 0.85 + Random().nextDouble() * 0.3;
    return max(
      5,
      (ataque * multiplier * randomFactor + velocidadBonus).round(),
    );
  }

  void _endBattle(String resultado) {
    setState(() {
      mensajeBatalla = resultado;
      turnoJugador = false;
    });
    playEffect('sounds/Defeat.mp3');
    musicPlayer.stop();
  }

  void atacar() {
    if (!turnoJugador) return;
    final currentIA = pokemonActualIA;
    final currentJugador = pokemonActualJugador;
    if (currentIA == null || currentJugador == null) return;

    final int dano = _calculateDamage(currentJugador, currentIA);
    setState(() {
      currentIA['vida'] -= dano;
      if (currentIA['vida'] < 0) currentIA['vida'] = 0;
      mensajeBatalla =
          '${currentJugador['pokemon']} atacó a ${currentIA['pokemon']} y causó $dano de daño.';
    });

    playEffect('sounds/Hit.mp3');

    if (currentIA['vida'] <= 0) {
      setState(() {
        mensajeBatalla += '\n${currentIA['pokemon']} fue derrotado.';
      });
      indexActualIA++;
      if (indexActualIA >= widget.equipoIA.length) {
        _endBattle('¡Ganaste la batalla!');
        return;
      }
    }

    setState(() {
      turnoJugador = false;
    });

    Future.delayed(const Duration(seconds: 2), () {
      if (mounted && !turnoJugador && indexActualIA < widget.equipoIA.length) {
        ataqueIA();
      }
    });
  }

  void ataqueIA() {
    if (turnoJugador) return;
    final currentIA = pokemonActualIA;
    final currentJugador = pokemonActualJugador;
    if (currentIA == null || currentJugador == null) return;

    final int dano = _calculateDamage(currentIA, currentJugador);
    setState(() {
      currentJugador['vida'] -= dano;
      if (currentJugador['vida'] < 0) currentJugador['vida'] = 0;
      mensajeBatalla =
          '${currentIA['pokemon']} atacó a ${currentJugador['pokemon']} y causó $dano de daño.';
    });

    playEffect('sounds/Hit.mp3');

    if (currentJugador['vida'] <= 0) {
      setState(() {
        mensajeBatalla += '\n${currentJugador['pokemon']} fue derrotado.';
      });
      indexActualJugador++;
      if (indexActualJugador >= widget.equipoJugador.length) {
        _endBattle('¡Perdiste la batalla!');
        return;
      }
    }

    setState(() {
      turnoJugador = true;
    });
  }

  Future<void> cambiarPokemon() async {
    final opciones = widget.equipoJugador
        .asMap()
        .entries
        .where(
          (entry) => entry.key != indexActualJugador && entry.value['vida'] > 0,
        )
        .toList();

    if (opciones.isEmpty) return;

    final seleccion = await showDialog<int>(
      context: context,
      builder: (context) {
        return SimpleDialog(
          title: const Text('Elegir Pok�mon'),
          children: opciones
              .map(
                (entry) => SimpleDialogOption(
                  onPressed: () => Navigator.pop(context, entry.key),
                  child: Text(entry.value['pokemon']),
                ),
              )
              .toList(),
        );
      },
    );

    if (seleccion == null) return;

    final currentJugador = pokemonActualJugador;
    setState(() {
      indexActualJugador = seleccion;
      mensajeBatalla =
          '${currentJugador?['pokemon'] ?? 'Tu Pokémon'} se unió a la batalla. ¡Prepárate!';
    });
    playEffect('sounds/Choosing_pokemon.mp3');
  }

  Future<void> capturar() async {
    final enemigo = pokemonActualIA;
    if (enemigo == null || enemigo['vida'] <= 0) return;

    final vidaActual = enemigo['vida'];
    final vidaMax = enemigo['vidaMax'];
    final probabilidad = (1 - (vidaActual / vidaMax)).clamp(0.1, 1.0);
    final exito = Random().nextDouble() < probabilidad;

    if (exito) {
      await DatabaseHelper.instance.capturePokemonConSprite(
        enemigo['id'],
        enemigo['pokemon'],
        'desconocida', // tipo
        'desconocida', // rareza
        enemigo['velocidad'],
        enemigo['vida'],
        enemigo['ataque'],
        null, // imagePath
        enemigo['spriteUrl'],
      );
      setState(() {
        mensajeBatalla = '¡${enemigo['pokemon']} capturado!';
        batallaTermino = true;
      });
    } else {
      setState(() {
        mensajeBatalla = 'Falló la captura. (Prob: ${(probabilidad * 100).toInt()}%)';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool gano = indexActualIA >= widget.equipoIA.length;
    final bool perdio = indexActualJugador >= widget.equipoJugador.length;
    final bool batallaTerminoFinal = batallaTermino || gano || perdio;
    final bool puedeCambiar =
        !batallaTerminoFinal &&
        turnoJugador &&
        widget.equipoJugador.where((p) => p['vida'] > 0).length > 1;
    final currentIA = pokemonActualIA;
    final currentJugador = pokemonActualJugador;

    return WillPopScope(
      onWillPop: () async => batallaTerminoFinal,
      child: Scaffold(
        appBar: AppBar(title: const Text('Batalla')),
        body: Column(
          children: [
            Expanded(
              child: Container(
                color: Colors.red[50],
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        currentIA?['pokemon']?.toString() ?? 'Enemigo',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Image.network(
                        currentIA?['spriteUrl']?.toString() ?? '',
                        height: 120,
                        errorBuilder: (context, error, stackTrace) =>
                            Container(height: 120, color: Colors.grey[200]),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Vida: ${currentIA?['vida'] ?? 0} / ${currentIA?['vidaMax'] ?? 1}',
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value:
                                (currentIA?['vida'] ?? 0) /
                                (currentIA?['vidaMax'] ?? 1),
                            minHeight: 16,
                            backgroundColor: Colors.red[200],
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              Colors.green,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Container(
              color: Colors.blue[50],
              padding: const EdgeInsets.all(12),
              child: Text(
                mensajeBatalla,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
            ),
            Expanded(
              child: Container(
                color: Colors.blue[50],
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        currentJugador?['pokemon']?.toString() ?? 'Jugador',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Image.network(
                        currentJugador?['spriteUrl']?.toString() ?? '',
                        height: 120,
                        errorBuilder: (context, error, stackTrace) =>
                            Container(height: 120, color: Colors.grey[200]),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Vida: ${currentJugador?['vida'] ?? 0} / ${currentJugador?['vidaMax'] ?? 1}',
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value:
                                (currentJugador?['vida'] ?? 0) /
                                (currentJugador?['vidaMax'] ?? 1),
                            minHeight: 16,
                            backgroundColor: Colors.red[200],
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              Colors.green,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (!batallaTerminoFinal)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    if (turnoJugador) ...[
                      ElevatedButton.icon(
                        onPressed: atacar,
                        icon: const Icon(Icons.flash_on),
                        label: const Text('Atacar'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(double.infinity, 50),
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (puedeCambiar)
                        ElevatedButton.icon(
                          onPressed: cambiarPokemon,
                          icon: const Icon(Icons.swap_horiz),
                          label: const Text('Cambiar Pok�mon'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blueGrey,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(double.infinity, 50),
                          ),
                        ),
                      if (widget.isCaptureMode)
                        ElevatedButton.icon(
                          onPressed: capturar,
                          icon: const Icon(Icons.catching_pokemon),
                          label: const Text('Capturar'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.purple,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(double.infinity, 50),
                          ),
                        ),
                    ] else ...[
                      const SizedBox(
                        height: 50,
                        child: Center(child: CircularProgressIndicator()),
                      ),
                    ],
                  ],
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.all(16),
                child: ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Volver'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(double.infinity, 50),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    musicPlayer.dispose();
    effectPlayer.dispose();
    super.dispose();
  }
}
