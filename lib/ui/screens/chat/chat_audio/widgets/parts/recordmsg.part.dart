part of "../chat_widget.dart";

class RecordMessage extends StatefulWidget {
  final String url;
  final bool isSentByMe;

  const RecordMessage({super.key, required this.url, required this.isSentByMe});

  @override
  State<RecordMessage> createState() => _RecordMessageState();
}

class _RecordMessageState extends State<RecordMessage> {
  final AudioPlayer audioPlayer = AudioPlayer();

  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  bool _isPlaying = false;
  bool _sourcePrepared = false;

  static const List<double> _waveform = [
    .30,
    .55,
    .82,
    .42,
    .67,
    .95,
    .52,
    .36,
    .75,
    .48,
    .90,
    .62,
    .35,
    .72,
    .98,
    .50,
    .68,
    .40,
    .84,
    .58,
    .32,
    .76,
    .46,
    .88,
  ];

  @override
  void initState() {
    super.initState();

    audioPlayer.onDurationChanged.listen((duration) {
      if (!mounted) return;

      setState(() {
        _duration = duration;
      });
    });

    audioPlayer.onPositionChanged.listen((position) {
      if (!mounted) return;

      setState(() {
        _position = position;
      });
    });

    audioPlayer.onPlayerStateChanged.listen((state) {
      if (!mounted) return;

      setState(() {
        _isPlaying = state == PlayerState.playing;
      });
    });

    audioPlayer.onPlayerComplete.listen((_) {
      if (!mounted) return;

      setState(() {
        _position = Duration.zero;
        _isPlaying = false;
      });
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _prepareSource();
    });
  }

  Future<void> _prepareSource() async {
    if (_sourcePrepared) return;

    try {
      if (widget.url.startsWith('http://') ||
          widget.url.startsWith('https://')) {
        await audioPlayer.setSource(UrlSource(widget.url));
      } else {
        await audioPlayer.setSource(DeviceFileSource(widget.url));
      }

      _sourcePrepared = true;

      final duration = await audioPlayer.getDuration();

      if (duration != null && mounted) {
        setState(() {
          _duration = duration;
        });
      }
    } catch (_) {
      // Playback itself will retry source loading on tap.
    }
  }

  Future<void> _togglePlayback() async {
    if (_isPlaying) {
      await audioPlayer.pause();
      return;
    }

    if (!_sourcePrepared) {
      await _prepareSource();
    }

    if (_position > Duration.zero &&
        (_duration == Duration.zero || _position < _duration)) {
      await audioPlayer.resume();
      return;
    }

    if (widget.url.startsWith('http://') || widget.url.startsWith('https://')) {
      await audioPlayer.play(UrlSource(widget.url));
    } else {
      await audioPlayer.play(DeviceFileSource(widget.url));
    }

    _sourcePrepared = true;
  }

  String _formatDuration(Duration duration) {
    final totalSeconds = duration.inSeconds < 0 ? 0 : duration.inSeconds;
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;

    return '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }

  Future<void> _seekFromTap(TapDownDetails details, double width) async {
    if (_duration.inMilliseconds <= 0 || width <= 0) return;

    final ratio = (details.localPosition.dx / width).clamp(0.0, 1.0);

    final target = Duration(
      milliseconds: (_duration.inMilliseconds * ratio).round(),
    );

    await audioPlayer.seek(target);

    if (mounted) {
      setState(() => _position = target);
    }
  }

  @override
  void dispose() {
    audioPlayer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activeColor = widget.isSentByMe
        ? context.color.primaryColor
        : context.color.territoryColor;

    final inactiveColor = activeColor.withValues(alpha: 0.28);

    final progress = _duration.inMilliseconds <= 0
        ? 0.0
        : (_position.inMilliseconds / _duration.inMilliseconds).clamp(0.0, 1.0);

    final displayDuration = _duration > Duration.zero ? _duration : _position;

    return SizedBox(
      width: 190,
      child: Row(
        children: [
          InkWell(
            onTap: _togglePlayback,
            borderRadius: BorderRadius.circular(30),
            child: SizedBox(
              width: 32,
              height: 32,
              child: Icon(
                _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                color: activeColor,
                size: 27,
              ),
            ),
          ),
          const SizedBox(width: 5),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (details) =>
                      _seekFromTap(details, constraints.maxWidth),
                  child: SizedBox(
                    height: 36,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: List.generate(_waveform.length, (index) {
                        final barProgress = (index + 1) / _waveform.length;

                        final played = barProgress <= progress;

                        return Expanded(
                          child: Align(
                            alignment: Alignment.center,
                            child: Container(
                              margin: const EdgeInsets.symmetric(
                                horizontal: 0.7,
                              ),
                              height: 7 + (_waveform[index] * 23),
                              decoration: BoxDecoration(
                                color: played ? activeColor : inactiveColor,
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(width: 7),
          SizedBox(
            width: 38,
            child: CustomText(
              _formatDuration(displayDuration),
              fontSize: context.font.small,
              textAlign: TextAlign.end,
              color: widget.isSentByMe
                  ? context.color.primaryColor
                  : context.color.textColorDark,
            ),
          ),
        ],
      ),
    );
  }
}
