import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../src/blog_rules.dart';
import '../src/theme_provider.dart';
import '../widgets/newsletter_subscribe_widget.dart';
import '../widgets/widgets.dart';
import 'package:gp_faucet/src/brand_colors.dart';

/// Web address of a post's static article page (built at deploy time by
/// tools/blog/build_blog.mjs). Keep this rule identical to articleSlug() there.
String articleUrl(String topic, String docId) {
  var s = topic.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-');
  s = s.replaceAll(RegExp(r'^-+|-+$'), '');
  if (s.length > 60) s = s.substring(0, 60);
  s = s.replaceAll(RegExp(r'-+$'), '');
  if (s.isEmpty) s = 'post';
  final shortId = docId.length > 8 ? docId.substring(0, 8) : docId;
  return 'https://goldenpaw.dog/articles/$s-$shortId/';
}

class BlogPage extends StatefulWidget {
  const BlogPage({super.key});

  @override
  State<BlogPage> createState() => _BlogPageState();
}

class _BlogPageState extends State<BlogPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _showArticleDialog(BuildContext context, String content, bool isDark, Color titleColor, {String? pageUrl}) {
    showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          backgroundColor: isDark ? themeProvider.darkGreyBoxColor : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          child: Container(
            width: 800, // Max width for reading
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 4,
                        children: [
                    if (pageUrl != null) ...[
                      TextButton.icon(
                        onPressed: () => launchUrl(Uri.parse(pageUrl)),
                        icon: const Icon(Icons.open_in_new, size: 18, color: kGold),
                        label: const Text('Open as page', style: TextStyle(color: kGold)),
                      ),
                      TextButton.icon(
                        onPressed: () async {
                          await Clipboard.setData(ClipboardData(text: pageUrl));
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Link copied. Share it anywhere!')),
                            );
                          }
                        },
                        icon: const Icon(Icons.link, size: 18, color: kGold),
                        label: const Text('Copy link', style: TextStyle(color: kGold)),
                      ),
                    ],
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close, color: titleColor),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                Expanded(
                  child: SingleChildScrollView(
                    child: MarkdownBody(
                      data: content,
                      selectable: true,
                      styleSheet: MarkdownStyleSheet(
                        h2: TextStyle(color: titleColor, fontWeight: FontWeight.bold, fontSize: 24, height: 1.5),
                        h3: TextStyle(color: titleColor, fontWeight: FontWeight.bold, fontSize: 20, height: 1.5),
                        p: TextStyle(color: isDark ? Colors.white70 : Colors.black87, fontSize: 16, height: 1.6),
                        listBullet: TextStyle(color: isDark ? Colors.white70 : Colors.black87, fontSize: 16, height: 1.6),
                        strong: TextStyle(color: titleColor, fontWeight: FontWeight.bold),
                        a: const TextStyle(color: kGold, decoration: TextDecoration.underline),
                      ),
                      onTapLink: (text, href, title) {
                        if (href != null) {
                          launchUrl(Uri.parse(href));
                        }
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showSubmissionDialog(BuildContext context, String category) {
    final titleController = TextEditingController();
    final contentController = TextEditingController();
    final isDark = themeProvider.isDarkMode;
    final titleColor = isDark ? Colors.white : Colors.black87;

    showDialog(
      context: context,
      builder: (context) {
        bool isSubmitting = false;
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              backgroundColor: isDark ? themeProvider.darkGreyBoxColor : Colors.white,
              title: Text("Submit to ${category == 'user_post' ? 'User Posts' : 'Suggestions'}", style: TextStyle(color: titleColor)),
              content: SingleChildScrollView(
                child: SizedBox(
                  width: 600,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: titleController,
                        style: TextStyle(color: titleColor),
                        decoration: InputDecoration(
                          labelText: "Title",
                          labelStyle: TextStyle(color: isDark ? Colors.white54 : Colors.black54),
                        ),
                      ),
                      const SizedBox(height: 20),
                      TextField(
                        controller: contentController,
                        style: TextStyle(color: titleColor),
                        maxLines: 8,
                        decoration: InputDecoration(
                          labelText: "Content (Markdown supported)",
                          labelStyle: TextStyle(color: isDark ? Colors.white54 : Colors.black54),
                          alignLabelWithHint: true,
                          border: const OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        "Note: Your submission will be reviewed by an admin before it goes live.",
                        style: TextStyle(color: kGold.shade700, fontSize: 12),
                      )
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text("CANCEL", style: TextStyle(color: Colors.grey)),
                ),
                ElevatedButton(
                  onPressed: isSubmitting
                      ? null
                      : () async {
                          if (titleController.text.trim().isEmpty || contentController.text.trim().isEmpty) return;
                          setState(() => isSubmitting = true);
                          try {
                            await FirebaseFirestore.instance.collection('blog_posts').add({
                              'topic': titleController.text.trim(),
                              'content': contentController.text.trim(),
                              'category': category,
                              'approved': false,
                              'likedBy': [],
                              'dislikedBy': [],
                              'created_at': FieldValue.serverTimestamp(),
                            });
                            if (context.mounted) {
                              Navigator.of(context).pop();
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text("Submitted for review!")),
                              );
                            }
                          } catch (e) {
                            setState(() => isSubmitting = false);
                          }
                        },
                  style: ElevatedButton.styleFrom(backgroundColor: kGold),
                  child: isSubmitting
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                      : const Text("SUBMIT", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ],
            );
          }
        );
      },
    );
  }

  Future<void> _toggleVote(String docId, String type, List currentList, List oppositeList, String collection) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("You must be logged in to vote.")));
      return;
    }
    
    final uid = user.uid;
    final docRef = FirebaseFirestore.instance.collection(collection).doc(docId);

    if (type == 'like') {
      if (currentList.contains(uid)) {
        await docRef.update({'likedBy': FieldValue.arrayRemove([uid])});
      } else {
        await docRef.update({
          'likedBy': FieldValue.arrayUnion([uid]),
          'dislikedBy': FieldValue.arrayRemove([uid])
        });
      }
    } else {
      if (currentList.contains(uid)) {
        await docRef.update({'dislikedBy': FieldValue.arrayRemove([uid])});
      } else {
        await docRef.update({
          'dislikedBy': FieldValue.arrayUnion([uid]),
          'likedBy': FieldValue.arrayRemove([uid])
        });
      }
    }
  }

  Widget _buildPostsList(bool isDark, Color titleColor, String collection, {String? categoryFilter, bool requiresApproval = false, String orderByField = 'created_at'}) {
    final List<Map<String, dynamic>> defaultPosts = [];
    if (categoryFilter == 'daily_blog') {
      defaultPosts.add({
        'id': 'pinned_timewall_update',
        'topic': 'Important Status Update: TimeWall Payouts & 2x Pet XP Boost! 🐾',
        'content': '''## Hello Golden Paw Fam! 🐾

We wanted to post an honest update on what is happening behind the scenes.

### ⏳ TimeWall Payouts Temporarily Suspended
Our third-party offerwall provider (**TimeWall**) has temporarily paused withdrawal processing while Golden Paw undergoes standard background checks. 

Here is what you need to know:
* **You can still earn on TimeWall:** You can still complete tasks, click ads, and build up your balance inside TimeWall.
* **Withdrawals from TimeWall are on hold:** Payouts will resume as soon as the background check verification is finalized.
* **Golden Paw Faucet, Ads & Daily Promos are 100% active:** You can continue rolling the faucet, watching ads, rolling the daily promo, and withdrawing those funds normally.

### 🎁 2x Pet XP Boost
To apologize for any inconvenience and thank you for sticking with us, **all pets will receive 2x XP for the next week!**

### 💬 Need Help?
If you run into any trouble with anything on the site, or spotted something we might have missed, please don't hesitate to reach out to us! You can find our contact details in the footer at the bottom of the page.

Thank you all for your patience and support!''',
        'date_str': '2026-10-10',
        'likedBy': <String>[],
        'dislikedBy': <String>[],
      });
    } else if (collection == 'updates') {
      defaultPosts.add({
        'id': 'pinned_support_update',
        'topic': 'Need Help or Found an Issue? 🛠️',
        'content': "If you are having any trouble with anything on the site, or spotted something we might have missed, please don't hesitate to get in touch with us! Our contact details are located in the footer.",
        'date_str': '2026-10-10',
        'likedBy': <String>[],
        'dislikedBy': <String>[],
      });
      defaultPosts.add({
        'id': 'pinned_timewall_update_short',
        'topic': 'TimeWall Payout Update & 2x Pet XP Boost ⏳',
        'content': "TimeWall payouts are temporarily suspended while Golden Paw completes standard background checks. You can still complete tasks and earn from TimeWall, and Golden Paw's faucet, ads, and daily promos are 100% active and withdrawable! To thank you for your patience, all pets get 2x XP this week!",
        'date_str': '2026-10-10',
        'likedBy': <String>[],
        'dislikedBy': <String>[],
      });
    }

    Query query = FirebaseFirestore.instance.collection(collection).orderBy(orderByField, descending: true);
    
    if (categoryFilter != null) {
      query = query.where('category', isEqualTo: categoryFilter);
    }
    if (requiresApproval) {
      query = query.where('approved', isEqualTo: true);
    }

    return StreamBuilder<QuerySnapshot>(
      stream: query.snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting && defaultPosts.isEmpty) {
          return const Center(child: CircularProgressIndicator(color: kGold));
        }

        final List<Map<String, dynamic>> allPosts = List.from(defaultPosts);
        if (snapshot.hasData && snapshot.data!.docs.isNotEmpty) {
          for (var doc in snapshot.data!.docs) {
            if (retiredPostIds.contains(doc.id)) continue;
            final data = Map<String, dynamic>.from(doc.data() as Map<String, dynamic>);
            data['id'] = doc.id;
            final topic = data['topic'] ?? (data['title'] ?? '');
            if (!defaultPosts.any((p) => p['topic'] == topic)) {
              allPosts.add(data);
            }
          }
        }

        if (allPosts.isEmpty) {
          return Center(
            child: Text('No posts found in this section yet.',
                style: TextStyle(color: titleColor, fontSize: 18)),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.all(15),
          physics: const BouncingScrollPhysics(),
          itemCount: allPosts.length,
          separatorBuilder: (context, index) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final post = allPosts[index];
            final docId = post['id']?.toString() ?? '';
            final content = cleanBlogContent((post['content'] ?? (post['message'] ?? '')).toString());
            final topic = post['topic'] ?? (post['title'] ?? 'Untitled');
            final externalUrl = post['external_url'];
            final createdAt = post[orderByField];
            
            final likedBy = List<String>.from(post['likedBy'] ?? []);
            final dislikedBy = List<String>.from(post['dislikedBy'] ?? []);
            
            final user = FirebaseAuth.instance.currentUser;
            final uid = user?.uid;

            String dateStr = post['date_str'] ?? '';
            if (dateStr.isEmpty && createdAt != null && createdAt is Timestamp) {
              final dt = createdAt.toDate();
              dateStr = '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
            }

            return InkWell(
              onTap: () {
                if (externalUrl != null && externalUrl.toString().isNotEmpty) {
                  launchUrl(Uri.parse(externalUrl.toString()));
                } else {
                  final hasPage = collection == 'blog_posts' &&
                      (categoryFilter == 'daily_blog' || categoryFilter == 'newsletter') &&
                      docId.isNotEmpty;
                  _showArticleDialog(
                    context,
                    content,
                    isDark,
                    titleColor,
                    pageUrl: hasPage ? articleUrl(topic.toString(), docId) : null,
                  );
                }
              },
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 15),
                decoration: BoxDecoration(
                  color: isDark ? Colors.black26 : Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: kGold, width: 0.5),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            topic,
                            style: TextStyle(
                              color: titleColor,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (dateStr.isNotEmpty) ...[
                            const SizedBox(height: 5),
                            Row(
                              children: [
                                const Icon(Icons.calendar_today, size: 12, color: kGold),
                                const SizedBox(width: 5),
                                Text(
                                  dateStr,
                                  style: TextStyle(
                                    color: isDark ? Colors.white54 : Colors.black54,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    // Votes
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: Icon(uid != null && likedBy.contains(uid) ? Icons.thumb_up : Icons.thumb_up_alt_outlined, 
                            color: uid != null && likedBy.contains(uid) ? Colors.green : Colors.grey, size: 18),
                          onPressed: () {
                            if (docId.startsWith('pinned_')) {
                              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Official announcement!")));
                              return;
                            }
                            _toggleVote(docId, 'like', likedBy, dislikedBy, collection);
                          },
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                        ),
                        const SizedBox(width: 4),
                        Text("${likedBy.length}", style: TextStyle(color: titleColor, fontSize: 14)),
                        const SizedBox(width: 12),
                        IconButton(
                          icon: Icon(uid != null && dislikedBy.contains(uid) ? Icons.thumb_down : Icons.thumb_down_alt_outlined, 
                            color: uid != null && dislikedBy.contains(uid) ? Colors.red : Colors.grey, size: 18),
                          onPressed: () {
                            if (docId.startsWith('pinned_')) {
                              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Official announcement!")));
                              return;
                            }
                            _toggleVote(docId, 'dislike', dislikedBy, likedBy, collection);
                          },
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                        ),
                        const SizedBox(width: 4),
                        Text("${dislikedBy.length}", style: TextStyle(color: titleColor, fontSize: 14)),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      appBar: const GlobalAppBar(showBackArrow: true),
      body: PageWithFooter(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: ListenableBuilder(
            listenable: themeProvider,
            builder: (context, _) {
              final isDark = themeProvider.isDarkMode;
              final titleColor = isDark ? Colors.white : Colors.black87;
              
              return Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: isDark ? themeProvider.darkGreyBoxColor : Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isDark ? themeProvider.darkGreyBorder : Colors.grey.shade300,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 10,
                      offset: const Offset(0, 5),
                    )
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const Text(
                      "Golden Paw Community & Blog",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: kGold,
                      ),
                    ),
                    const SizedBox(height: 20),
                    const NewsletterSubscribeWidget(),
                    const AdsterraBanner(
                      padding: EdgeInsets.symmetric(vertical: 24),
                    ),
                    TabBar(
                      controller: _tabController,
                      isScrollable: true,
                      labelColor: kGold,
                      unselectedLabelColor: isDark ? Colors.white54 : Colors.black54,
                      indicatorColor: kGold,
                      tabs: const [
                        Tab(text: "Daily Blogs"),
                        Tab(text: "Newsletters"),
                        Tab(text: "Updates Board"),
                        Tab(text: "User Posts"),
                        Tab(text: "Suggestions"),
                      ],
                    ),
                    const SizedBox(height: 15),
                    Container(
                      height: 500, // Fixed height to allow scrolling within the box
                      decoration: BoxDecoration(
                        color: isDark ? Colors.black12 : Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(color: kGold.withValues(alpha: 0.3)),
                      ),
                      child: TabBarView(
                        controller: _tabController,
                        children: [
                          _buildPostsList(isDark, titleColor, 'blog_posts', categoryFilter: 'daily_blog', requiresApproval: true),
                          _buildPostsList(isDark, titleColor, 'blog_posts', categoryFilter: 'newsletter', requiresApproval: true),
                          _buildPostsList(isDark, titleColor, 'updates', orderByField: 'timestamp'), // Pulls directly from updates collection
                          Stack(
                            children: [
                              _buildPostsList(isDark, titleColor, 'blog_posts', categoryFilter: 'user_post', requiresApproval: true),
                              Positioned(
                                bottom: 15,
                                right: 15,
                                child: FloatingActionButton.extended(
                                  onPressed: () => _showSubmissionDialog(context, 'user_post'),
                                  backgroundColor: kGold,
                                  icon: const Icon(Icons.edit, color: Colors.white),
                                  label: const Text("Write a Post", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                                ),
                              )
                            ],
                          ),
                          Stack(
                            children: [
                              _buildPostsList(isDark, titleColor, 'blog_posts', categoryFilter: 'suggestion', requiresApproval: true),
                              Positioned(
                                bottom: 15,
                                right: 15,
                                child: FloatingActionButton.extended(
                                  onPressed: () => _showSubmissionDialog(context, 'suggestion'),
                                  backgroundColor: kGold,
                                  icon: const Icon(Icons.lightbulb, color: Colors.white),
                                  label: const Text("Submit Suggestion", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                                ),
                              )
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

