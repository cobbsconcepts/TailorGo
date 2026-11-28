import 'package:flutter/material.dart';

import 'measurement_preparation_screen.dart';
import 'sleeve_selection_screen.dart';

class GarmentSelectionScreen extends StatefulWidget {
  final String customerId;
  final String customerName;
  final String gender;

  const GarmentSelectionScreen({
    super.key,
    required this.customerId,
    required this.customerName,
    required this.gender,
  });

  @override
  State<GarmentSelectionScreen> createState() =>
      _GarmentSelectionScreenState();
}

class _GarmentSelectionScreenState
    extends State<GarmentSelectionScreen> {
  int? _selectedIndex;

  final List<_GarmentOption> _garments = const [
    _GarmentOption(
      name: "Women's Dress",
      asset: 'assets/images/women_dress.png',
      icon: Icons.checkroom_rounded,
    ),
    _GarmentOption(
      name: "Men's Shirt",
      asset: 'assets/images/men_shirt.png',
      icon: Icons.dry_cleaning_rounded,
    ),
    _GarmentOption(
      name: 'Trousers',
      asset: 'assets/images/trousers.png',
      icon: Icons.straighten_rounded,
    ),
    _GarmentOption(
      name: 'Skirt',
      asset: 'assets/images/skirt.png',
      icon: Icons.checkroom_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final selected = _selectedIndex == null
        ? null
        : _garments[_selectedIndex!];

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF111827),
        elevation: 0,
        title: const Text(
          'Choose Garment',
          style: TextStyle(
            fontWeight: FontWeight.w700,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Column(
          children: [
            _buildProgress(),

            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  20,
                  20,
                  20,
                  24,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'What are you measuring?',
                      style: TextStyle(
                        fontSize: 25,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF111827),
                      ),
                    ),

                    const SizedBox(height: 8),

                    Text(
                      'Choose the garment so TailorGo knows which measurements are needed.',
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.45,
                        color: Colors.grey.shade600,
                      ),
                    ),

                    const SizedBox(height: 24),

                    GridView.builder(
                      shrinkWrap: true,
                      physics:
                      const NeverScrollableScrollPhysics(),
                      itemCount: _garments.length,
                      gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 14,
                        mainAxisSpacing: 14,
                        childAspectRatio: 0.88,
                      ),
                      itemBuilder: (
                          context,
                          index,
                          ) {
                        return _buildGarmentCard(
                          index,
                          _garments[index],
                        );
                      },
                    ),

                    const SizedBox(height: 22),

                    if (selected != null)
                      _buildSelectionInfo(
                        selected.name,
                      ),
                  ],
                ),
              ),
            ),

            _buildContinueButton(
              selected,
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // PROGRESS
  // ===========================================================================

  Widget _buildProgress() {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 20,
        vertical: 12,
      ),
      child: Row(
        children: [
          _progressStep(
            label: 'Customer',
            active: true,
          ),
          _progressLine(),
          _progressStep(
            label: 'Garment',
            active: true,
          ),
          _progressLine(),
          _progressStep(
            label: 'Camera',
            active: false,
          ),
        ],
      ),
    );
  }

  Widget _progressStep({
    required String label,
    required bool active,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: active
                ? const Color(0xFF2563EB)
                : const Color(0xFFE2E8F0),
            shape: BoxShape.circle,
          ),
          child: Icon(
            active
                ? Icons.check_rounded
                : Icons.circle_outlined,
            size: 17,
            color: active
                ? Colors.white
                : const Color(0xFF94A3B8),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: active
                ? FontWeight.w700
                : FontWeight.w500,
            color: active
                ? const Color(0xFF2563EB)
                : const Color(0xFF94A3B8),
          ),
        ),
      ],
    );
  }

  Widget _progressLine() {
    return Expanded(
      child: Container(
        height: 2,
        margin: const EdgeInsets.only(bottom: 20),
        color: const Color(0xFFE2E8F0),
      ),
    );
  }

  // ===========================================================================
  // GARMENT CARD
  // ===========================================================================

  Widget _buildGarmentCard(
      int index,
      _GarmentOption garment,
      ) {
    final selected = _selectedIndex == index;

    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedIndex = index;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected
                ? const Color(0xFF2563EB)
                : const Color(0xFFE2E8F0),
            width: selected ? 2 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(
                alpha: selected ? 0.08 : 0.04,
              ),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.asset(
                        garment.asset,
                        width: double.infinity,
                        fit: BoxFit.contain,
                        errorBuilder: (
                            context,
                            error,
                            stackTrace,
                            ) {
                          return Container(
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius:
                              BorderRadius.circular(14),
                            ),
                            child: Icon(
                              garment.icon,
                              size: 60,
                              color:
                              const Color(0xFF2563EB),
                            ),
                          );
                        },
                      ),
                    ),
                  ),

                  const SizedBox(height: 10),

                  Text(
                    garment.name,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF111827),
                    ),
                  ),
                ],
              ),
            ),

            if (selected)
              Positioned(
                top: 10,
                right: 10,
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: const BoxDecoration(
                    color: Color(0xFF2563EB),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check_rounded,
                    size: 18,
                    color: Colors.white,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // SELECTION INFO
  // ===========================================================================

  Widget _buildSelectionInfo(
      String garmentName,
      ) {
    final bool isMenShirt =
        garmentName == "Men's Shirt";

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFFBFDBFE),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline_rounded,
            color: Color(0xFF2563EB),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              isMenShirt
                  ? 'Next, choose whether this shirt has short or long sleeves.'
                  : 'TailorGo will guide you through the measurements needed for $garmentName.',
              style: const TextStyle(
                color: Color(0xFF1E40AF),
                fontSize: 13,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // CONTINUE
  // ===========================================================================

  Widget _buildContinueButton(
      _GarmentOption? selected,
      ) {
    final enabled = selected != null;

    return Container(
      padding: const EdgeInsets.fromLTRB(
        20,
        12,
        20,
        20,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: SizedBox(
        width: double.infinity,
        height: 54,
        child: ElevatedButton(
          onPressed: enabled
              ? () {
            if (selected.name == "Men's Shirt") {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      SleeveSelectionScreen(
                        customerId: widget.customerId,
                        customerName:
                        widget.customerName,
                        gender: widget.gender,
                      ),
                ),
              );
              return;
            }

            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    MeasurementPreparationScreen(
                      customerId: widget.customerId,
                      customerName:
                      widget.customerName,
                      gender: widget.gender,
                      garmentName:
                      selected.name,
                      garmentImageAsset:
                      selected.asset,
                    ),
              ),
            );
          }
              : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF2563EB),
            disabledBackgroundColor:
            const Color(0xFFE2E8F0),
            foregroundColor: Colors.white,
            disabledForegroundColor:
            const Color(0xFF94A3B8),
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          child: Text(
            enabled
                ? 'Continue'
                : 'Choose a Garment',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// MODEL
// =============================================================================

class _GarmentOption {
  final String name;
  final String asset;
  final IconData icon;

  const _GarmentOption({
    required this.name,
    required this.asset,
    required this.icon,
  });
}