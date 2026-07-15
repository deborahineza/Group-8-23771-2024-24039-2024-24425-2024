import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

const String _apiUrl = 'http://localhost/study_planner/goals.php';

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'My Study Planner',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Map<String, dynamic>> _goals = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetchGoals();
  }

  Future<void> _fetchGoals() async {
    setState(() { _loading = true; _error = null; });
    try {
      final res = await http.get(Uri.parse(_apiUrl));
      final List data = jsonDecode(res.body);
      setState(() {
        _goals = data.map((e) => Map<String, dynamic>.from(e)).toList();
        _loading = false;
      });
    } catch (e) {
      setState(() { _error = 'Failed to connect to server'; _loading = false; });
    }
  }

  Future<void> _toggleGoal(int index) async {
    final goal = _goals[index];
    final newDone = !(goal['done'] as bool);
    setState(() => _goals[index]['done'] = newDone);
    await http.put(
      Uri.parse(_apiUrl),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'id': goal['id'], 'done': newDone ? 1 : 0}),
    );
  }

  Future<void> _deleteGoal(int index) async {
    final id = _goals[index]['id'];
    setState(() => _goals.removeAt(index));
    await http.delete(
      Uri.parse(_apiUrl),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'id': id}),
    );
  }

  Future<void> _openGoalScreen({Map<String, dynamic>? existing, int? index}) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => AddGoalScreen(existing: existing)),
    );
    if (result == null || result is! Map<String, dynamic>) return;

    if (index != null) {
      // Edit
      setState(() => _goals[index] = {..._goals[index], ...result});
      await http.put(
        Uri.parse(_apiUrl),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'id': _goals[index]['id'], 'subject': result['subject'], 'hours': result['hours']}),
      );
    } else {
      // Add
      final res = await http.post(
        Uri.parse(_apiUrl),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'subject': result['subject'], 'hours': result['hours']}),
      );
      final newGoal = Map<String, dynamic>.from(jsonDecode(res.body));
      setState(() => _goals.insert(0, newGoal));
    }
  }

  int get totalGoals => _goals.length;
  int get totalHours => _goals.fold<int>(0, (sum, g) => sum + (g['hours'] as int));
  int get completedGoals => _goals.where((g) => g['done'] == true).length;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('My Study Planner ($completedGoals / $totalGoals done)'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _fetchGoals),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.wifi_off, size: 64, color: Colors.grey),
                      const SizedBox(height: 16),
                      Text(_error!, style: const TextStyle(fontSize: 16, color: Colors.grey)),
                      const SizedBox(height: 16),
                      ElevatedButton(onPressed: _fetchGoals, child: const Text('Retry')),
                    ],
                  ),
                )
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          StatCard(label: "Goals", value: totalGoals.toString(), icon: Icons.assignment_outlined, color: Colors.indigo),
                          StatCard(label: "Hours", value: "${totalHours}h", icon: Icons.hourglass_empty, color: Colors.orange),
                          StatCard(label: "Done", value: completedGoals.toString(), icon: Icons.check_circle_outline, color: Colors.green),
                        ],
                      ),
                    ),
                    const Divider(),
                    Expanded(
                      child: _goals.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.menu_book, size: 64, color: Colors.grey.shade400),
                                  const SizedBox(height: 16),
                                  Text('No goals yet — add one!',
                                      style: TextStyle(fontSize: 18, color: Colors.grey.shade600, fontWeight: FontWeight.w500)),
                                ],
                              ),
                            )
                          : ListView.builder(
                              itemCount: _goals.length,
                              itemBuilder: (context, index) {
                                final goal = _goals[index];
                                final bool isDone = goal['done'] == true;
                                return Card(
                                  margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                                  color: isDone ? Colors.green.shade50 : Colors.white,
                                  child: ListTile(
                                    leading: IconButton(
                                      onPressed: () => _toggleGoal(index),
                                      icon: Icon(
                                        isDone ? Icons.check_circle : Icons.radio_button_off,
                                        color: isDone ? Colors.green : Colors.grey,
                                      ),
                                    ),
                                    title: Text(
                                      goal['subject'],
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        decoration: isDone ? TextDecoration.lineThrough : TextDecoration.none,
                                        color: isDone ? Colors.grey : Colors.black87,
                                      ),
                                    ),
                                    subtitle: Text('${goal['hours']} hours planned',
                                        style: TextStyle(color: isDone ? Colors.grey.shade600 : Colors.grey.shade700)),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                          icon: const Icon(Icons.edit, color: Colors.indigo),
                                          onPressed: () => _openGoalScreen(existing: goal, index: index),
                                        ),
                                        IconButton(
                                          icon: const Icon(Icons.delete, color: Colors.redAccent),
                                          onPressed: () => _deleteGoal(index),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openGoalScreen(),
        child: const Icon(Icons.add),
      ),
    );
  }
}

class StatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const StatCard({super.key, required this.label, required this.value, required this.icon, required this.color});

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 3,
      child: Container(
        width: 100,
        padding: const EdgeInsets.all(12.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(height: 8),
            Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color)),
            const SizedBox(height: 4),
            Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: Colors.grey)),
          ],
        ),
      ),
    );
  }
}

class AddGoalScreen extends StatefulWidget {
  final Map<String, dynamic>? existing;
  const AddGoalScreen({super.key, this.existing});

  @override
  State<AddGoalScreen> createState() => _AddGoalScreenState();
}

class _AddGoalScreenState extends State<AddGoalScreen> {
  late final TextEditingController _subjectController;
  late final TextEditingController _hoursController;
  String? _subjectError;
  String? _hoursError;

  @override
  void initState() {
    super.initState();
    _subjectController = TextEditingController(text: widget.existing?['subject'] ?? '');
    _hoursController = TextEditingController(
        text: widget.existing != null ? '${widget.existing!['hours']}' : '');
  }

  void _saveGoal() {
    final String subjectText = _subjectController.text.trim();
    final String hoursText = _hoursController.text.trim();
    String? subError;
    String? hrsError;

    if (subjectText.isEmpty) subError = "Subject cannot be empty";
    final parsedHours = int.tryParse(hoursText);
    if (hoursText.isEmpty) {
      hrsError = "Hours cannot be empty";
    } else if (parsedHours == null) {
      hrsError = "Must be a valid whole number";
    } else if (parsedHours <= 0) {
      hrsError = "Hours must be greater than 0";
    }

    if (subError != null || hrsError != null) {
      setState(() { _subjectError = subError; _hoursError = hrsError; });
      return;
    }

    Navigator.pop(context, {"subject": subjectText, "hours": parsedHours});
  }

  @override
  void dispose() {
    _subjectController.dispose();
    _hoursController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isEditing = widget.existing != null;
    return Scaffold(
      appBar: AppBar(title: Text(isEditing ? 'Edit Study Goal' : 'Add Study Goal')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _subjectController,
              decoration: InputDecoration(
                labelText: 'Subject Name',
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.book),
                errorText: _subjectError,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _hoursController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Hours Planned',
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.hourglass_bottom),
                errorText: _hoursError,
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _saveGoal,
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                backgroundColor: Colors.indigo,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.save),
              label: Text(
                isEditing ? 'Update Goal' : 'Save Goal',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
