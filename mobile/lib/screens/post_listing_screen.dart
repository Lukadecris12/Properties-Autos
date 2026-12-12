import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/api_service.dart';
import '../widgets/auto_hide_app_bar_scaffold.dart';
import 'subscription_screen.dart';

class PostListingScreen extends StatefulWidget {
  const PostListingScreen({Key? key}) : super(key: key);

  @override
  State<PostListingScreen> createState() => _PostListingScreenState();
}

class _PostListingScreenState extends State<PostListingScreen> {
  String _assetType = 'PROPERTY'; // PROPERTY or AUTO
  String _transactionType = 'SALE'; // SALE (BUY) or RENT
  String _category = 'RESIDENTIAL'; // RESIDENTIAL, LAND, VEHICLE

  final _titleController = TextEditingController();
  final _priceController = TextEditingController();
  final _cityController = TextEditingController(text: 'Lekki, Lagos');
  final _stateController = TextEditingController(text: 'Lagos');
  final _descController = TextEditingController();
  final _specsController = TextEditingController();
  final _imageUrlController = TextEditingController();
  final List<String> _photos = [];
  final List<Map<String, String>> _documents = [];
  bool _uploadingDoc = false;
  bool _submitting = false;
  final ApiService _apiService = ApiService();

  Future<void> _pickAndUploadDocument() async {
    if (_documents.length >= 5) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Maximum 5 supporting documents allowed.')),
      );
      return;
    }
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: ImageSource.gallery);
      if (picked == null) return;
      setState(() => _uploadingDoc = true);
      final uploadedUrl = await _apiService.uploadDocumentFile(picked.path);
      if (mounted) {
        setState(() {
          _documents.add({
            'url': uploadedUrl,
            'name': picked.name,
          });
          _uploadingDoc = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _uploadingDoc = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Document upload failed: $e')),
        );
      }
    }
  }

  void _removeDocument(int index) {
    setState(() {
      _documents.removeAt(index);
    });
  }

  void _addPhoto() {
    final url = _imageUrlController.text.trim();
    if (url.isEmpty) return;
    if (_photos.length >= 19) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Maximum 19 photos allowed per listing.')),
      );
      return;
    }
    setState(() {
      _photos.add(url);
      _imageUrlController.clear();
    });
  }

  void _removePhoto(int index) {
    setState(() {
      _photos.removeAt(index);
    });
  }

  void _submitListing() async {
    final title = _titleController.text.trim();
    final price = _priceController.text.trim();

    if (title.isEmpty || price.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please provide at least a title and price.')),
      );
      return;
    }

    setState(() => _submitting = true);

    // Subscription Quota Enforcement Check
    final usage = await _apiService.fetchMySubscriptionUsage();
    if (usage.listingAllowance > 0 && usage.activeListingsCount >= usage.listingAllowance) {
      if (mounted) {
        setState(() => _submitting = false);
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: const Color(0xFF111827),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Color(0xFF1F2937))),
            title: Row(
              children: const [
                Icon(Icons.warning_amber_rounded, color: Colors.amber, size: 24),
                SizedBox(width: 8),
                Text('Listing Quota Reached', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
              ],
            ),
            content: Text(
              'You have published ${usage.activeListingsCount} of ${usage.listingAllowance} allowed listings on the ${usage.planName} tier. Upgrade your subscription to publish additional properties and vehicles.',
              style: const TextStyle(color: Colors.grey, fontSize: 12),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel', style: TextStyle(color: Colors.grey))),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF059669)),
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const SubscriptionScreen()));
                },
                child: const Text('Upgrade Plan', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        );
      }
      return;
    }

    final cleanPrice = double.tryParse(price.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0.0;
    final cat = _assetType == 'AUTO' ? 'VEHICLE' : _category;

    await _apiService.createListing(
      title: title,
      transactionType: _transactionType,
      assetCategory: cat,
      price: cleanPrice,
      description: _descController.text.trim().isNotEmpty ? _descController.text.trim() : title,
      state: _stateController.text.trim().isNotEmpty ? _stateController.text.trim() : 'Lagos',
      city: _cityController.text.trim().isNotEmpty ? _cityController.text.trim() : 'Lekki',
      rentalPeriod: _transactionType == 'RENT' ? 'per_year' : null,
      photos: _photos,
      attributes: {
        'specs': _specsController.text.trim(),
        if (_documents.isNotEmpty) 'documents': _documents,
      },
    );

    if (mounted) {
      setState(() => _submitting = false);
      _titleController.clear();
      _priceController.clear();
      _descController.clear();
      _specsController.clear();
      _imageUrlController.clear();
      _photos.clear();
      _documents.clear();

      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xFF111827),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: const [
              Icon(Icons.check_circle, color: Color(0xFF10B981), size: 28),
              SizedBox(width: 8),
              Text('Listing Published!', style: TextStyle(color: Colors.white, fontSize: 18)),
            ],
          ),
          content: const Text(
            'Your asset has been published and submitted for Title Verification & Safety Inspection. It is now live in the Properties & Autos marketplace.',
            style: TextStyle(color: Color(0xFF9CA3AF), fontSize: 13),
          ),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF059669)),
              onPressed: () => Navigator.pop(ctx),
              child: const Text('View in Marketplace', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B0F19),
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(16, AutoHideHeaderScope.topOffsetOf(context) + 16, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF111827),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFF1F2937)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF059669).withOpacity(0.2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.add_business, color: Color(0xFF10B981), size: 24),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Publish New Listing', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
                        SizedBox(height: 2),
                        Text('Reach thousands of verified buyers, tenants, and investors.', style: TextStyle(fontSize: 11, color: Colors.grey)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Asset Type Switcher (Property vs Automobile)
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      setState(() {
                        _assetType = 'PROPERTY';
                        _category = 'RESIDENTIAL';
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: _assetType == 'PROPERTY' ? const Color(0xFF059669) : const Color(0xFF1F2937),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: _assetType == 'PROPERTY' ? const Color(0xFF10B981) : const Color(0xFF374151),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: const [
                          Icon(Icons.home_work, color: Colors.white, size: 18),
                          SizedBox(width: 8),
                          Text('Real Estate', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      setState(() {
                        _assetType = 'AUTO';
                        _category = 'VEHICLE';
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: _assetType == 'AUTO' ? const Color(0xFF059669) : const Color(0xFF1F2937),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: _assetType == 'AUTO' ? const Color(0xFF10B981) : const Color(0xFF374151),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: const [
                          Icon(Icons.directions_car, color: Colors.white, size: 18),
                          SizedBox(width: 8),
                          Text('Automobiles', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Transaction Type (BUY vs RENT)
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _transactionType = 'SALE'),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: _transactionType == 'SALE' ? const Color(0xFF064E3B) : const Color(0xFF111827),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: _transactionType == 'SALE' ? const Color(0xFF10B981) : const Color(0xFF1F2937),
                        ),
                      ),
                      child: const Center(
                        child: Text('For Sale (BUY)', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _transactionType = 'RENT'),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: _transactionType == 'RENT' ? const Color(0xFF064E3B) : const Color(0xFF111827),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: _transactionType == 'RENT' ? const Color(0xFF10B981) : const Color(0xFF1F2937),
                        ),
                      ),
                      child: const Center(
                        child: Text('For Rent / Lease', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12)),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // If Property, Category Selector (Houses vs Land)
            if (_assetType == 'PROPERTY') ...[
              DropdownButtonFormField<String>(
                value: _category == 'VEHICLE' ? 'RESIDENTIAL' : _category,
                dropdownColor: const Color(0xFF1F2937),
                style: const TextStyle(color: Colors.white, fontSize: 13),
                decoration: InputDecoration(
                  labelText: 'Property Category',
                  labelStyle: const TextStyle(color: Colors.grey, fontSize: 12),
                  filled: true,
                  fillColor: const Color(0xFF111827),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFF1F2937))),
                ),
                items: const [
                  DropdownMenuItem(value: 'RESIDENTIAL', child: Text('Houses & Apartments (Duplexes, Flats, Villas)')),
                  DropdownMenuItem(value: 'LAND', child: Text('Land & Commercial Plots')),
                ],
                onChanged: (val) {
                  if (val != null) setState(() => _category = val);
                },
              ),
              const SizedBox(height: 14),
            ],

            // Title
            TextField(
              controller: _titleController,
              style: const TextStyle(color: Colors.white, fontSize: 13),
              decoration: InputDecoration(
                labelText: 'Listing Title',
                labelStyle: const TextStyle(color: Colors.grey, fontSize: 12),
                hintText: _assetType == 'PROPERTY'
                    ? 'e.g. 5-Bedroom Detached Villa with Pool'
                    : 'e.g. 2023 Mercedes-Benz G63 AMG BiTurbo',
                hintStyle: const TextStyle(color: Colors.grey, fontSize: 12),
                filled: true,
                fillColor: const Color(0xFF111827),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFF1F2937))),
              ),
            ),
            const SizedBox(height: 14),

            // Price & Currency
            TextField(
              controller: _priceController,
              keyboardType: TextInputType.number,
              style: const TextStyle(color: Colors.white, fontSize: 13),
              decoration: InputDecoration(
                labelText: 'Price in NGN (₦)',
                labelStyle: const TextStyle(color: Colors.grey, fontSize: 12),
                hintText: 'e.g. 350000000',
                hintStyle: const TextStyle(color: Colors.grey, fontSize: 12),
                filled: true,
                fillColor: const Color(0xFF111827),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFF1F2937))),
              ),
            ),
            const SizedBox(height: 14),

            // Location: City & State
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _cityController,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                    decoration: InputDecoration(
                      labelText: 'City / Area',
                      labelStyle: const TextStyle(color: Colors.grey, fontSize: 12),
                      filled: true,
                      fillColor: const Color(0xFF111827),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFF1F2937))),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _stateController,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                    decoration: InputDecoration(
                      labelText: 'State',
                      labelStyle: const TextStyle(color: Colors.grey, fontSize: 12),
                      filled: true,
                      fillColor: const Color(0xFF111827),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFF1F2937))),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Key Specs
            TextField(
              controller: _specsController,
              style: const TextStyle(color: Colors.white, fontSize: 13),
              decoration: InputDecoration(
                labelText: _assetType == 'PROPERTY'
                    ? 'Specifications (Bedrooms, Bathrooms, Title)'
                    : 'Vehicle Specs (Year, Mileage, Fuel, Transmission)',
                labelStyle: const TextStyle(color: Colors.grey, fontSize: 12),
                hintText: _assetType == 'PROPERTY'
                    ? 'e.g. 5 beds, 6 baths, Governor\'s Consent'
                    : 'e.g. 2023, 12,000km, Petrol, Automatic',
                hintStyle: const TextStyle(color: Colors.grey, fontSize: 12),
                filled: true,
                fillColor: const Color(0xFF111827),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFF1F2937))),
              ),
            ),
            const SizedBox(height: 14),

            // Photos & Media Showcase (Up to 19 pictures)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Photos & Showcase (Max 19)',
                  style: TextStyle(color: Color(0xFF10B981), fontSize: 13, fontWeight: FontWeight.bold),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: _photos.length >= 19 ? const Color(0xFF78350F) : const Color(0xFF064E3B),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${_photos.length} / 19 Added',
                    style: TextStyle(
                      color: _photos.length >= 19 ? Colors.amber : Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _imageUrlController,
                    enabled: _photos.length < 19,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                    decoration: InputDecoration(
                      labelText: _photos.length >= 19 ? 'Maximum 19 photos reached' : 'Photo Link / URL',
                      labelStyle: const TextStyle(color: Colors.grey, fontSize: 12),
                      hintText: 'https://images.unsplash.com/...',
                      hintStyle: const TextStyle(color: Colors.grey, fontSize: 12),
                      filled: true,
                      fillColor: const Color(0xFF111827),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFF1F2937))),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF059669),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  ),
                  onPressed: _photos.length < 19 ? _addPhoto : null,
                  icon: const Icon(Icons.add_photo_alternate, size: 18, color: Colors.white),
                  label: const Text('Add', style: TextStyle(color: Colors.white, fontSize: 12)),
                ),
              ],
            ),

            if (_photos.isNotEmpty) ...[
              const SizedBox(height: 10),
              SizedBox(
                height: 80,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _photos.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, idx) {
                    final photoUrl = _photos[idx];
                    final isCover = idx == 0;
                    return Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            width: 100,
                            height: 80,
                            color: const Color(0xFF1F2937),
                            child: Image.network(
                              photoUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const Center(
                                child: Icon(Icons.broken_image, color: Colors.grey, size: 24),
                              ),
                            ),
                          ),
                        ),
                        if (isCover)
                          Positioned(
                            bottom: 4,
                            left: 4,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFF059669),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text('Cover', style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold)),
                            ),
                          ),
                        Positioned(
                          top: 2,
                          right: 2,
                          child: InkWell(
                            onTap: () => _removePhoto(idx),
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                color: Colors.black.withOpacity(0.7),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.close, color: Colors.redAccent, size: 14),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
            const SizedBox(height: 14),

            // Description
            TextField(
              controller: _descController,
              maxLines: 4,
              style: const TextStyle(color: Colors.white, fontSize: 13),
              decoration: InputDecoration(
                labelText: 'Comprehensive Description',
                labelStyle: const TextStyle(color: Colors.grey, fontSize: 12),
                hintText: 'Detail architectural features, luxury finishes, security estate parameters, or vehicle service history...',
                hintStyle: const TextStyle(color: Colors.grey, fontSize: 12),
                filled: true,
                fillColor: const Color(0xFF111827),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFF1F2937))),
              ),
            ),
            const SizedBox(height: 16),

            // Supporting Documents (Optional)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF111827),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF1F2937)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: const [
                      Icon(Icons.description_outlined, color: Color(0xFF10B981), size: 18),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Supporting Documents (Optional)',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _assetType == 'PROPERTY'
                        ? 'Optionally attach Title Deed, C of O, or Survey Plan (up to 5 files).'
                        : 'Optionally attach Vehicle Registration, Customs Papers, or Insurance (up to 5 files).',
                    style: const TextStyle(color: Colors.grey, fontSize: 11),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFF374151)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                    onPressed: (_uploadingDoc || _documents.length >= 5) ? null : _pickAndUploadDocument,
                    icon: _uploadingDoc
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF10B981)),
                          )
                        : const Icon(Icons.upload_file, size: 16, color: Color(0xFF10B981)),
                    label: Text(
                      _uploadingDoc ? 'Uploading Document...' : 'Attach Document Image / Scan',
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                    ),
                  ),
                  if (_documents.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    ..._documents.asMap().entries.map((entry) {
                      final idx = entry.key;
                      final doc = entry.value;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0B1220),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFF1F2937)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.insert_drive_file_outlined, size: 16, color: Color(0xFF10B981)),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                doc['name'] ?? 'Document ${idx + 1}',
                                style: const TextStyle(color: Colors.white70, fontSize: 12),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            InkWell(
                              onTap: () => _removeDocument(idx),
                              child: const Icon(Icons.close, size: 16, color: Colors.redAccent),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Submit Button
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF059669),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: _submitting
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Icon(Icons.rocket_launch, color: Colors.white, size: 20),
                label: Text(
                  _submitting ? 'Publishing...' : 'Publish Listing to Marketplace',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                ),
                onPressed: _submitting ? null : _submitListing,
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
