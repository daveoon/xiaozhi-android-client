import 'package:flutter/material.dart';
import 'package:ai_assistant/providers/config_provider.dart';
import 'package:ai_assistant/services/dify_service.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'dart:math' as math;

class TestScreen extends StatefulWidget {
  const TestScreen({super.key});

  @override
  TestScreenState createState() => TestScreenState();
}

class TestScreenState extends State<TestScreen> {
  final _logs = <String>[];
  bool _isTesting = false;
  final ScrollController _scrollController = ScrollController();
  static const String _conversationMapKey = 'dify_conversation_map';

  void _addLog(String log) {
    setState(() {
      _logs.add('${DateTime.now().toString().substring(11, 19)}: $log');
      // 限制日志行数
      if (_logs.length > 100) {
        _logs.removeRange(0, _logs.length - 100);
      }
    });

    // 滚动到底部
    Future.delayed(const Duration(milliseconds: 10), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _testConsistentSession() async {
    final config = Provider.of<ConfigProvider>(context, listen: false);

    if (config.difyConfig == null) {
      _addLog('Error: Dify API not configured!');
      return;
    }

    setState(() {
      _isTesting = true;
      _logs.clear();
    });

    _addLog('Starting session consistency test...');

    try {
      // 创建一个测试会话ID
      final sessionId = const Uuid().v4();
      _addLog('Using session ID: $sessionId');

      final difyService = await DifyService.create(
        apiKey: config.difyConfig!.apiKey,
        apiUrl: config.difyConfig!.apiUrl,
      );

      // 发送第一条消息
      _addLog('Sending first message');
      final response1 = await difyService.sendMessage(
        'This is test message 1',
        sessionId: sessionId,
      );
      _addLog(
        'Received reply: ${response1.substring(0, math.min(20, response1.length))}...',
      );
      await _printCurrentSessions();

      // 等待一秒
      await Future.delayed(const Duration(seconds: 1));

      // 发送第二条消息
      _addLog('Sending second message');
      final response2 = await difyService.sendMessage(
        'This is test message 2',
        sessionId: sessionId,
      );
      _addLog(
        'Received reply: ${response2.substring(0, math.min(20, response2.length))}...',
      );
      await _printCurrentSessions();

      // 等待一秒
      await Future.delayed(const Duration(seconds: 1));

      // 发送第三条消息
      _addLog('Sending third message');
      final response3 = await difyService.sendMessage(
        'This is test message 3',
        sessionId: sessionId,
      );
      _addLog(
        'Received reply: ${response3.substring(0, math.min(20, response3.length))}...',
      );

      // 打印结果
      await _printCurrentSessions();

      _addLog('Test completed');
    } catch (e) {
      _addLog('Test failed: $e');
    } finally {
      setState(() {
        _isTesting = false;
      });
    }
  }

  Future<void> _testResetSession() async {
    final config = Provider.of<ConfigProvider>(context, listen: false);

    if (config.difyConfig == null) {
      _addLog('Error: Dify API not configured!');
      return;
    }

    setState(() {
      _isTesting = true;
      _logs.clear();
    });

    _addLog('Starting session reset test...');

    try {
      // 创建一个测试会话ID
      final sessionId = const Uuid().v4();
      _addLog('Using session ID: $sessionId');

      final difyService = await DifyService.create(
        apiKey: config.difyConfig!.apiKey,
        apiUrl: config.difyConfig!.apiUrl,
      );

      // 先发送一条消息
      _addLog('Sending pre-reset message');
      final response1 = await difyService.sendMessage(
        'This is a pre-reset message',
        sessionId: sessionId,
      );
      _addLog(
        'Received reply: ${response1.substring(0, math.min(20, response1.length))}...',
      );

      // 打印当前会话ID
      await _printCurrentSessions();

      // 重置会话
      _addLog('Resetting session');
      await difyService.clearConversation(sessionId);

      // 打印重置后的会话ID
      await _printCurrentSessions();

      // 发送重置后的消息
      _addLog('Sending post-reset message');
      final response2 = await difyService.sendMessage(
        'This is a post-reset message',
        sessionId: sessionId,
      );
      _addLog(
        'Received reply: ${response2.substring(0, math.min(20, response2.length))}...',
      );

      // 打印最终会话ID
      await _printCurrentSessions();

      _addLog('Test completed');
    } catch (e) {
      _addLog('Test failed: $e');
    } finally {
      setState(() {
        _isTesting = false;
      });
    }
  }

  Future<void> _printStoredSessions() async {
    setState(() {
      _isTesting = true;
      _logs.clear();
    });

    _addLog('Fetching stored session IDs...');

    try {
      await _printCurrentSessions();
      _addLog('Completed');
    } catch (e) {
      _addLog('Failed: $e');
    } finally {
      setState(() {
        _isTesting = false;
      });
    }
  }

  Future<void> _printCurrentSessions() async {
    final prefs = await SharedPreferences.getInstance();
    final mapJson = prefs.getString(_conversationMapKey);
    if (mapJson == null || mapJson.isEmpty) {
      _addLog('No stored session IDs');
      return;
    }

    final Map<String, dynamic> loadedMap = jsonDecode(mapJson);
    _addLog('Stored session IDs:');
    loadedMap.forEach((sessionId, conversationId) {
      _addLog('- Session: $sessionId => conversation ID: $conversationId');
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Dify Session ID Test'),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete),
            onPressed:
                _logs.isEmpty ? null : () => setState(() => _logs.clear()),
            tooltip: 'Clear logs',
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: _isTesting ? null : _testConsistentSession,
                    child: const Text('Test session consistency'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _isTesting ? null : _testResetSession,
                    child: const Text('Test session reset'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _isTesting ? null : _printStoredSessions,
                    child: const Text('View stored sessions'),
                  ),
                ),
              ],
            ),
          ),
          const Divider(),
          Expanded(child: _buildLogView()),
        ],
      ),
    );
  }

  Widget _buildLogView() {
    if (_logs.isEmpty) {
      return const Center(child: Text('No logs. Run a test to see results.'));
    }

    return Stack(
      children: [
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: ListView.builder(
            controller: _scrollController,
            itemCount: _logs.length,
            itemBuilder: (context, index) {
              return Text(
                _logs[index],
                style: TextStyle(
                  fontFamily: 'monospace',
                  color: _getLogColor(_logs[index]),
                ),
              );
            },
          ),
        ),
        if (_isTesting)
          const Positioned.fill(
            child: Center(child: CircularProgressIndicator()),
          ),
      ],
    );
  }

  Color _getLogColor(String log) {
    final lower = log.toLowerCase();
    if (lower.contains('error') || lower.contains('fail')) {
      return Colors.red;
    } else if (lower.contains('completed') || lower.contains('success')) {
      return Colors.green;
    } else if (lower.contains('session') || lower.contains('conversation id')) {
      return Colors.blue;
    } else {
      return Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    }
  }
}
