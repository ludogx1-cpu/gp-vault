import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../src/friendly_date.dart';
import '../../src/theme_provider.dart';
import 'package:gp_faucet/src/brand_colors.dart';

class UpdatesBox extends StatelessWidget {
  const UpdatesBox({super.key});

  // Always shown at the end of the list, after the latest news.
  static const List<Map<String, String>> pinnedUpdates = [
    {
      'title': 'Need Help or Found an Issue? 🛠️',
      'message': "If you are having any trouble with anything on the site, or spotted something we might have missed, please don't hesitate to get in touch with us! Our contact details are located in the footer.",
    },
  ];

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('updates')
          .orderBy('timestamp', descending: true)
          .limit(10)
          .snapshots(),
      builder: (context, snapshot) {
        final List<Map<String, dynamic>> allUpdates = [];

        if (snapshot.hasData && snapshot.data!.docs.isNotEmpty) {
          for (var doc in snapshot.data!.docs) {
            final data = doc.data() as Map<String, dynamic>;
            final title = data['title'] ?? '';
            if (!pinnedUpdates.any((p) => p['title'] == title)) {
              allUpdates.add(data);
            }
          }
        }
        allUpdates.addAll(pinnedUpdates);

        return ListenableBuilder(
          listenable: themeProvider,
          builder: (context, _) {
            final isDark = themeProvider.isDarkMode;
            return Container(
              width: double.infinity,
              constraints: const BoxConstraints(maxWidth: 800),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: isDark ? themeProvider.darkGreyBoxColor : kGold.shade50,
                borderRadius: BorderRadius.circular(15),
                border: Border.all(
                  color: kGold,
                  width: 0.5,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.campaign, color: isDark ? kGold : kGold.shade800),
                      const SizedBox(width: 8),
                      Text(
                        "LATEST UPDATES",
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                          color: isDark ? kGold : kGold.shade900,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Container(
                    constraints: const BoxConstraints(maxHeight: 250),
                    child: Scrollbar(
                      child: SingleChildScrollView(
                        child: Column(
                          children: allUpdates.asMap().entries.map((entry) {
                            var data = entry.value;
                            final posted = data['timestamp'];
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 15, right: 10, left: 10),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Text(
                                    data['title'] ?? 'Update',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                      color: isDark ? Colors.white : Colors.black87,
                                    ),
                                  ),
                                  if (posted is Timestamp) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      friendlyDate(posted.toDate()),
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: isDark ? kGold : kGold.shade900,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 4),
                                  Text(
                                    data['content'] ?? (data['message'] ?? ''),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: isDark ? Colors.white70 : Colors.black54,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    "For support, contact: support@goldenpaw.dog",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: isDark ? Colors.white70 : Colors.black87,
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
