import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sinch_push/sinch_push.dart';

// Every value is optional. Pass real ones with --dart-define, for example
// --dart-define=SINCH_CLIENT_ID=... Nothing real belongs in this file.
const _clientId = String.fromEnvironment('SINCH_CLIENT_ID');
const _projectId = String.fromEnvironment('SINCH_PROJECT_ID');
const _configId = String.fromEnvironment('SINCH_CONFIG_ID');
const _region = String.fromEnvironment('SINCH_REGION', defaultValue: 'eu1');
// Only for a project outside of the standard regions.
const _chatHost = String.fromEnvironment('SINCH_CHAT_HOST');
const _pushHost = String.fromEnvironment('SINCH_PUSH_HOST');
const _relay = bool.fromEnvironment('SINCH_RELAY');
const _language = String.fromEnvironment('SINCH_LANGUAGE');
const _userId = String.fromEnvironment('SINCH_USER_ID');
const _digest = String.fromEnvironment('SINCH_DIGEST');

String _describe(SinchPushMessage m) =>
    'id=${m.messageId} title=${m.title} body=${m.body} data=${m.data}';

/// Runs without UI, so it only prints. `data['example_handler']` set to `hang`
/// or `throw` imitates a broken handler.
@pragma('vm:entry-point')
Future<void> sinchBackgroundHandler(SinchPushMessage message) async {
  debugPrint('SINCH_BACKGROUND_HANDLER ${_describe(message)}');
  switch (message.data['example_handler']) {
    case 'hang':
      await Completer<void>().future;
    case 'throw':
      throw StateError('thrown by the example handler');
  }
}

@pragma('vm:entry-point')
Future<void> firebaseBackgroundHandler(RemoteMessage message) async {
  debugPrint('FIREBASE_BACKGROUND_HANDLER data=${message.data}');
}

final ValueNotifier<List<String>> _events = ValueNotifier<List<String>>([]);

void _log(String line) {
  debugPrint('SINCH_EXAMPLE $line');
  _events.value = [line, ..._events.value];
}

Future<void> _run(String name, Future<Object?> Function() call) async {
  try {
    final result = await call();
    _log(result == null ? '$name: done' : '$name: $result');
  } catch (error) {
    _log('$name failed: $error');
  }
}

// Only shows that firebase_messaging keeps working next to sinch_push. The app
// runs without it when Firebase is not set up.
Future<void> _startFirebase() async {
  try {
    await Firebase.initializeApp();
    FirebaseMessaging.onBackgroundMessage(firebaseBackgroundHandler);
    FirebaseMessaging.onMessage.listen(
      (m) => _log('firebase onMessage data=${m.data}'),
    );
    FirebaseMessaging.onMessageOpenedApp.listen(
      (m) => _log('firebase onMessageOpenedApp data=${m.data}'),
    );
  } catch (error) {
    _log('Firebase not configured: $error');
  }
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  unawaited(
    _run(
      'onBackgroundMessage',
      () => SinchPush.instance
          .onBackgroundMessage(sinchBackgroundHandler)
          .then((_) => null),
    ),
  );
  unawaited(_startFirebase());
  runApp(const ExampleApp());
}

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) => const MaterialApp(home: HomePage());
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _client = TextEditingController(text: _clientId);
  final _project = TextEditingController(text: _projectId);
  final _config = TextEditingController(text: _configId);
  final _languageTag = TextEditingController(text: _language);
  final _user = TextEditingController(text: _userId);
  final _userDigest = TextEditingController(text: _digest);
  static const _regions = [
    SinchRegion.eu1,
    SinchRegion.us1,
    if (_chatHost != '' && _pushHost != '')
      SinchRegion.custom(chatHost: _chatHost, pushHost: _pushHost),
  ];
  SinchRegion _selectedRegion = _regions.firstWhere(
    (region) => region.name == _region,
    orElse: () => SinchRegion.eu1,
  );
  bool _relayEnabled = _relay;
  StreamSubscription<SinchPushMessage>? _received;
  StreamSubscription<SinchPushMessage>? _opened;

  @override
  void initState() {
    super.initState();
    if (_clientId.isNotEmpty && _projectId.isNotEmpty && _configId.isNotEmpty) {
      unawaited(_initialize());
    }
  }

  @override
  void dispose() {
    _received?.cancel();
    _opened?.cancel();
    for (final controller in [
      _client,
      _project,
      _config,
      _languageTag,
      _user,
      _userDigest,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _initialize() async {
    await _run('initialize', () async {
      await SinchPush.instance.initialize(
        SinchPushConfig(
          clientId: _client.text,
          projectId: _project.text,
          configId: _config.text,
          region: _selectedRegion,
          language: _languageTag.text.isEmpty ? null : _languageTag.text,
          relayEnabled: _relayEnabled,
        ),
      );
      _received ??= SinchPush.instance.onMessage.listen(
        (m) => _log('onMessage ${_describe(m)}'),
        onError: (Object e) => _log('onMessage error: $e'),
      );
      _opened ??= SinchPush.instance.onMessageOpened.listen(
        (m) => _log('onMessageOpened ${_describe(m)}'),
        onError: (Object e) => _log('onMessageOpened error: $e'),
      );
      await _initialMessage();
      return null;
    });
  }

  Future<void> _initialMessage() => _run('getInitialMessage', () async {
    final message = await SinchPush.instance.getInitialMessage();
    return message == null ? 'none' : _describe(message);
  });

  Widget _field(String label, TextEditingController controller) => TextField(
    controller: controller,
    autocorrect: false,
    decoration: InputDecoration(labelText: label),
  );

  Widget _button(String label, Future<void> Function() onPressed) =>
      FilledButton.tonal(onPressed: onPressed, child: Text(label));

  @override
  Widget build(BuildContext context) {
    final push = SinchPush.instance;
    return Scaffold(
      appBar: AppBar(title: const Text('Sinch Push example')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _field('Client ID', _client),
          _field('Project ID', _project),
          _field('Config ID', _config),
          _field('Language (optional)', _languageTag),
          _field('User ID (self-signed)', _user),
          _field('Digest (self-signed)', _userDigest),
          Row(
            children: [
              for (final region in _regions)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(region.name),
                    selected: _selectedRegion == region,
                    onSelected: (_) => setState(() => _selectedRegion = region),
                  ),
                ),
              FilterChip(
                label: const Text('Relay'),
                selected: _relayEnabled,
                onSelected: (value) => setState(() => _relayEnabled = value),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            children: [
              _button('Initialize', _initialize),
              _button(
                'Anonymous identity',
                () => _run(
                  'setIdentity',
                  () => push
                      .setIdentity(const SinchIdentity.anonymous())
                      .then((_) => null),
                ),
              ),
              _button(
                'Self-signed identity',
                () => _run(
                  'setIdentity',
                  () => push
                      .setIdentity(
                        SinchIdentity.selfSigned(
                          userId: _user.text,
                          digest: _userDigest.text,
                        ),
                      )
                      .then((_) => null),
                ),
              ),
              _button(
                'Remove identity',
                () => _run(
                  'removeIdentity',
                  () => push.removeIdentity().then((_) => null),
                ),
              ),
              _button(
                'Request permission',
                () => _run('requestPermission', push.requestPermission),
              ),
              _button('Request both permissions', () async {
                // Android shows one prompt at a time and cancels the other,
                // here the one of sinch_push.
                final firebase = _run(
                  'firebase requestPermission',
                  () async =>
                      (await FirebaseMessaging.instance.requestPermission())
                          .authorizationStatus,
                );
                await Future<void>.delayed(const Duration(milliseconds: 500));
                await _run('requestPermission', push.requestPermission);
                await firebase;
              }),
              _button(
                'Permission status',
                () => _run('permissionStatus', push.permissionStatus),
              ),
              _button('Initial message', _initialMessage),
              _button(
                'Register background handler',
                () => _run(
                  'onBackgroundMessage',
                  () => push
                      .onBackgroundMessage(sinchBackgroundHandler)
                      .then((_) => null),
                ),
              ),
            ],
          ),
          const Divider(),
          ValueListenableBuilder<List<String>>(
            valueListenable: _events,
            builder: (context, lines, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [for (final line in lines) Text(line)],
            ),
          ),
        ],
      ),
    );
  }
}
