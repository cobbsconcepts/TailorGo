import 'package:flutter/material.dart';

import '../data/local/tailorgo_database.dart';
import '../services/sync_refresh_notifier.dart';
import 'customer_details_screen.dart';
import 'customer_profile_screen.dart';

class CustomerListScreen extends StatefulWidget {
  final bool selectForOrder;

  const CustomerListScreen({super.key, this.selectForOrder = false});

  @override
  State<CustomerListScreen> createState() => _CustomerListScreenState();
}

class _CustomerListScreenState extends State<CustomerListScreen> {
  final TextEditingController _searchController = TextEditingController();

  List<Map<String, dynamic>> _customers = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    SyncRefreshNotifier.revision.addListener(_onSyncDataChanged);
    _loadCustomers();
  }

  void _onSyncDataChanged() {
    if (!mounted) return;
    _loadCustomers(query: _searchController.text.trim());
  }

  @override
  void dispose() {
    SyncRefreshNotifier.revision.removeListener(_onSyncDataChanged);
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadCustomers({String? query}) async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final customers = await TailorGoDatabase.instance.getCustomers(
        searchQuery: query,
      );

      if (!mounted) return;

      setState(() {
        _customers = customers;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _errorMessage = 'Unable to load customers. Please try again.';
      });
    }
  }

  Future<void> _openCustomer(Map<String, dynamic> customer) async {
    if (widget.selectForOrder) {
      Navigator.pop(context, customer);
      return;
    }

    final customerId = customer['id']?.toString();

    if (customerId == null || customerId.isEmpty) return;

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CustomerProfileScreen(customerId: customerId),
      ),
    );

    if (!mounted) return;

    _loadCustomers(query: _searchController.text.trim());
  }

  Future<void> _addCustomer() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CustomerDetailsScreen()),
    );

    if (!mounted) return;

    _loadCustomers(query: _searchController.text.trim());
  }

  String _customerName(Map<String, dynamic> customer) {
    final name = customer['name']?.toString().trim() ?? '';
    return name.isEmpty ? 'Unnamed customer' : name;
  }

  String _customerPhone(Map<String, dynamic> customer) {
    final phone = customer['phone']?.toString().trim() ?? '';
    return phone.isEmpty ? 'No phone number' : phone;
  }

  String _customerGender(Map<String, dynamic> customer) {
    final gender = customer['gender']?.toString().toLowerCase();

    if (gender == 'female') return 'Female';
    if (gender == 'male') return 'Male';

    return 'Customer';
  }

  String _customerInitials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();

    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();

    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFE),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF8FAFE),
        foregroundColor: const Color(0xFF10265A),
        elevation: 0,
        title: Text(
          widget.selectForOrder ? 'Select Customer' : 'Customers',
          style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            _buildSearchField(),
            _buildCustomerCount(),
            Expanded(child: _buildCustomerContent()),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addCustomer,
        backgroundColor: const Color(0xFF142A63),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text(
          'Add Customer',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }

  Widget _buildSearchField() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
      child: TextField(
        controller: _searchController,
        onChanged: (value) {
          _loadCustomers(query: value.trim());
        },
        decoration: InputDecoration(
          hintText: 'Search by name or phone',
          hintStyle: const TextStyle(color: Color(0xFF8797B2), fontSize: 13),
          prefixIcon: const Icon(
            Icons.search_rounded,
            color: Color(0xFF60769D),
          ),
          suffixIcon: _searchController.text.isNotEmpty
              ? IconButton(
                  onPressed: () {
                    _searchController.clear();
                    _loadCustomers();
                  },
                  icon: const Icon(Icons.close_rounded),
                )
              : null,
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(vertical: 15),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15),
            borderSide: const BorderSide(color: Color(0xFFDDE7F7)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15),
            borderSide: const BorderSide(color: Color(0xFFDDE7F7)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15),
            borderSide: const BorderSide(color: Color(0xFF2167E8), width: 1.5),
          ),
        ),
      ),
    );
  }

  Widget _buildCustomerCount() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
      child: Row(
        children: [
          Text(
            widget.selectForOrder ? 'Choose a customer' : 'Your customers',
            style: const TextStyle(
              color: Color(0xFF10265A),
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const Spacer(),
          if (!_isLoading)
            Text(
              '${_customers.length} ${_customers.length == 1 ? 'customer' : 'customers'}',
              style: const TextStyle(
                color: Color(0xFF60769D),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCustomerContent() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF2167E8)),
      );
    }

    if (_errorMessage != null) {
      return _buildErrorState();
    }

    if (_customers.isEmpty) {
      return _buildEmptyState();
    }

    return RefreshIndicator(
      color: const Color(0xFF2167E8),
      onRefresh: () => _loadCustomers(query: _searchController.text.trim()),
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 100),
        itemCount: _customers.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final customer = _customers[index];
          return _buildCustomerCard(customer);
        },
      ),
    );
  }

  Widget _buildCustomerCard(Map<String, dynamic> customer) {
    final name = _customerName(customer);
    final phone = _customerPhone(customer);
    final gender = _customerGender(customer);

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(17),
      child: InkWell(
        onTap: () => _openCustomer(customer),
        borderRadius: BorderRadius.circular(17),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(17),
            border: Border.all(color: const Color(0xFFDDE7F7)),
          ),
          child: Row(
            children: [
              Container(
                width: 49,
                height: 49,
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF2FF),
                  borderRadius: BorderRadius.circular(15),
                ),
                alignment: Alignment.center,
                child: Text(
                  _customerInitials(name),
                  style: const TextStyle(
                    color: Color(0xFF2167E8),
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF10265A),
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      phone,
                      style: const TextStyle(
                        color: Color(0xFF60769D),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      gender,
                      style: const TextStyle(
                        color: Color(0xFF8797B2),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.selectForOrder)
                const Icon(
                  Icons.check_circle_outline_rounded,
                  color: Color(0xFF2167E8),
                  size: 23,
                )
              else
                const Icon(
                  Icons.chevron_right_rounded,
                  color: Color(0xFF8797B2),
                  size: 25,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    final isSearching = _searchController.text.trim().isNotEmpty;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 86,
              height: 86,
              decoration: BoxDecoration(
                color: const Color(0xFFEAF2FF),
                borderRadius: BorderRadius.circular(26),
              ),
              child: const Icon(
                Icons.people_alt_rounded,
                color: Color(0xFF2167E8),
                size: 42,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              isSearching ? 'No customer found' : 'No customers yet',
              style: const TextStyle(
                color: Color(0xFF10265A),
                fontSize: 19,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              isSearching ? 'Try another name or phone number.' : 'Add your first customer to start keeping their details in one place.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFF60769D),
                fontSize: 13,
                height: 1.5,
              ),
            ),
            if (!isSearching) ...[
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: _addCustomer,
                icon: const Icon(Icons.person_add_alt_1_rounded),
                label: const Text('Add Customer'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF142A63),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 13,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              color: Color(0xFFE05A5A),
              size: 45,
            ),
            const SizedBox(height: 14),
            Text(
              _errorMessage!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF60769D), fontSize: 13),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () =>
                  _loadCustomers(query: _searchController.text.trim()),
              child: const Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }
}
