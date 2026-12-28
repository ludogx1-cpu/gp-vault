import 'package:flutter/material.dart';
import 'pet_collar_painter.dart';
import 'package:gp_faucet/src/brand_colors.dart';

/// The data model passed into the pet tabs so it stays stateless.
class PetTabsData {
  final String stage;
  final bool isDark;
  final List<String> ownedAccessories;
  final List<String> equippedAccessories;
  final List<String> ownedTricks;
  final Map<String, int> ownedConsumables;
  final List<String> ownedBalls;
  final String equippedBall;

  const PetTabsData({
    required this.stage,
    required this.isDark,
    required this.ownedAccessories,
    required this.equippedAccessories,
    required this.ownedTricks,
    required this.ownedConsumables,
    required this.ownedBalls,
    required this.equippedBall,
  });
}

/// Callbacks fired from within the tab views so the parent state can respond.
class PetTabsCallbacks {
  final void Function(String id, bool equip) onEquipAccessory;
  final void Function(String id, double price) onBuyAccessory;
  final void Function(String id) onUseConsumable;
  final void Function(String id, double price) onBuyConsumable;
  final void Function(String color) onEquipBall;
  final void Function(String color, double price) onBuyBall;
  final void Function(String color, int gpaws) onBuyGpawsBall;
  final void Function(String name) onPerformTrick;
  final void Function(String name, double price) onBuyTrick;

  const PetTabsCallbacks({
    required this.onEquipAccessory,
    required this.onBuyAccessory,
    required this.onUseConsumable,
    required this.onBuyConsumable,
    required this.onEquipBall,
    required this.onBuyBall,
    required this.onBuyGpawsBall,
    required this.onPerformTrick,
    required this.onBuyTrick,
  });
}

/// The tabbed area inside [ShibaPetWidget]: Info, Collars, Items, Balls, Tricks.
class PetTabsWidget extends StatelessWidget {
  final PetTabsData data;
  final PetTabsCallbacks callbacks;

  const PetTabsWidget({
    super.key,
    required this.data,
    required this.callbacks,
  });

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 5,
      child: Container(
        height: 185,
        margin: const EdgeInsets.only(top: 15),
        decoration: BoxDecoration(
          color: data.isDark
              ? kGold.withValues(alpha: 0.08)
              : kGold.shade50,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: kGold.withValues(alpha: 0.5)),
        ),
        child: Column(
          children: [
            TabBar(
              labelColor: data.isDark ? kGold : kGold.shade800,
              unselectedLabelColor:
                  data.isDark ? Colors.white54 : Colors.black54,
              indicatorColor: kGold,
              isScrollable: true,
              tabs: const [
                Tab(icon: Icon(Icons.info, size: 20), text: 'Info'),
                Tab(icon: Icon(Icons.loyalty, size: 20), text: 'Collars'),
                Tab(icon: Icon(Icons.fastfood, size: 20), text: 'Items'),
                Tab(
                  icon: Icon(Icons.sports_baseball, size: 20),
                  text: 'Balls',
                ),
                Tab(icon: Icon(Icons.star, size: 20), text: 'Tricks'),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _buildInfoTab(),
                  _buildCollarsTab(),
                  _buildConsumablesTab(),
                  _buildBallsTab(),
                  _buildTricksTab(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── Info ─────────────────────────────────────────────────────────────────
  Widget _buildInfoTab() {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: SingleChildScrollView(
        child: Text(
          '• Feed & Play: Costs 0.005 DOGE and returns 2x (0.01 DOGE) in 24 hours! If your balance is under 0.005 DOGE, it\'s FREE and returns 1.5x (0.0075 DOGE) after 24 hours!\n'
          '• Collars: Equip coloured collars to style your Shiba across every growth phase and boost PTC rewards up to +100%!\n'
          '• Stroke: Tap or stroke your Shiba to raise Attention & earn 5 XP!\n'
          '• Fetch: Swipe the ball! Costs Energy & Hunger, boosts Happiness & earns DOGE.\n'
          '• Boop: Every 30 mins, boop your Shiba\'s nose for +0.004 DOGE!\n'
          '• Walk: Walk your Shiba every 3 hours for up to 0.005 DOGE.\n'
          '• Items: Buy Medicine to cure sickness for FREE.',
          style: TextStyle(
            fontSize: 12,
            height: 1.4,
            color: data.isDark ? Colors.white70 : Colors.black87,
          ),
        ),
      ),
    );
  }

  // ─── Collars ──────────────────────────────────────────────────────────────
  Widget _buildCollarsTab() {
    if (data.stage == 'egg') {
      return const Center(
        child: Text(
          'Collars unlock at Baby stage!\n(Wait 2 days or use Admin controls)',
          textAlign: TextAlign.center,
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      );
    }

    final ownedNormalized = PetCollars.normalizeList(data.ownedAccessories);
    final activeCollarId = PetCollars.resolveActiveCollar(
      data.equippedAccessories,
    )?.id;

    return ListView(
      padding: const EdgeInsets.all(8),
      children: [
        for (final collar in PetCollars.all)
          _buildCollarItem(
            collar,
            isOwned: ownedNormalized.contains(collar.id),
            isEquipped: activeCollarId == collar.id,
          ),
      ],
    );
  }

  Widget _buildCollarItem(
    CollarStyle collar, {
    required bool isOwned,
    required bool isEquipped,
  }) {
    final dogePrice = (collar.usdtPrice * 8.0).toStringAsFixed(0);
    return ListTile(
      visualDensity: VisualDensity.compact,
      leading: CollarPreviewIcon(collarId: collar.id, size: 32),
      title: Text(
        collar.name,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
      ),
      subtitle: isOwned
          ? Text(
              isEquipped
                  ? '${collar.bonusLabel} • Wearing'
                  : collar.bonusLabel,
              style: TextStyle(
                fontSize: 10,
                fontWeight: isEquipped ? FontWeight.bold : FontWeight.normal,
                color: isEquipped ? kGold : Colors.green,
              ),
            )
          : Text(
              '\$${collar.usdtPrice.toStringAsFixed(2)} USDT | $dogePrice DOGE\n${collar.bonusLabel}',
              style: const TextStyle(fontSize: 10, color: kGold),
            ),
      trailing: isOwned
          ? ElevatedButton(
              onPressed: () =>
                  callbacks.onEquipAccessory(collar.id, !isEquipped),
              style: ElevatedButton.styleFrom(
                backgroundColor: isEquipped ? Colors.grey.shade700 : kCharcoal,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(64, 30),
              ),
              child: Text(
                isEquipped ? 'Unequip' : 'Equip',
                style: const TextStyle(fontSize: 10, color: Colors.white),
              ),
            )
          : ElevatedButton(
              onPressed: () =>
                  callbacks.onBuyAccessory(collar.id, collar.usdtPrice),
              style: ElevatedButton.styleFrom(
                backgroundColor: kGold,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(64, 30),
              ),
              child: const Text(
                'Buy',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                ),
              ),
            ),
    );
  }

  // ─── Consumables ──────────────────────────────────────────────────────────
  Widget _buildConsumablesTab() {
    if (data.stage == 'egg') {
      return const Center(
        child: Text(
          'Items unlock at Baby stage!\n(Wait 2 days or use Admin controls)',
          textAlign: TextAlign.center,
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(8),
      children: [
        _buildConsumableItem(
          'medicine',
          'Medicine',
          0.0,
          'Cures Sickness (FREE)',
          Icons.local_hospital,
        ),
      ],
    );
  }

  Widget _buildConsumableItem(
    String id,
    String name,
    double price,
    String desc,
    IconData icon,
  ) {
    final count = data.ownedConsumables[id] ?? 0;

    return ListTile(
      visualDensity: VisualDensity.compact,
      leading: Icon(icon, size: 30, color: kGold),
      title: Text(
        name,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
      ),
      subtitle: Text(
        'Owned: $count\n$desc',
        style: const TextStyle(fontSize: 10, color: Colors.grey),
      ),
      trailing: Wrap(
        spacing: 4,
        children: [
          if (count > 0)
            ElevatedButton(
              onPressed: () => callbacks.onUseConsumable(id),
              style: ElevatedButton.styleFrom(
                backgroundColor: kCharcoal,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(50, 30),
              ),
              child: const Text(
                'Use',
                style: TextStyle(fontSize: 10, color: Colors.white),
              ),
            ),
          ElevatedButton(
            onPressed: () => callbacks.onBuyConsumable(id, price),
            style: ElevatedButton.styleFrom(
              backgroundColor: kGold,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(50, 30),
            ),
            child: Text(
              price == 0.0 ? 'FREE' : '\$$price',
              style: const TextStyle(fontSize: 10, color: Colors.black),
            ),
          ),
        ],
      ),
    );
  }

  // ─── Balls ────────────────────────────────────────────────────────────────
  Widget _buildBallsTab() {
    if (data.stage == 'egg') {
      return const Center(
        child: Text(
          'Balls unlock at Baby stage!',
          textAlign: TextAlign.center,
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(8),
      children: [
        _buildBallItem('white', 'Classic White', 0.0, '0.0 DOGE | 1 XP'),
        _buildBallItem('red', 'Red Ball', 0.25, '0.0001 DOGE | 1 XP'),
        _buildBallItem('orange', 'Orange Ball', 0.75, '0.0002 DOGE | 2 XP'),
        _buildBallItem('yellow', 'Yellow Ball', 1.25, '0.0003 DOGE | 3 XP'),
        _buildBallItem('green', 'Green Ball', 1.75, '0.0004 DOGE | 4 XP'),
        _buildBallItem('blue', 'Blue Ball', 2.25, '0.0005 DOGE | 5 XP'),
        _buildBallItem('indigo', 'Indigo Ball', 2.75, '0.0006 DOGE | 6 XP'),
        _buildBallItem('violet', 'Violet Ball', 3.25, '0.0007 DOGE | 7 XP'),
        // Bought with GPAWS. Just for looks: these never pay DOGE. Prices
        // match GPAWS_BALL_PRICES in the backend, which has the final say.
        _buildBallItem('gold', 'Golden Ball', 0.0, 'Just for fun | 1 XP', gpaws: 25),
        _buildBallItem('pink', 'Pink Ball', 0.0, 'Just for fun | 1 XP', gpaws: 50),
        _buildBallItem('mint', 'Mint Ball', 0.0, 'Just for fun | 1 XP', gpaws: 100),
      ],
    );
  }

  Widget _buildBallItem(
    String color,
    String name,
    double price,
    String bonus, {
    int? gpaws,
  }) {
    final isOwned = data.ownedBalls.contains(color);
    final isEquipped = data.equippedBall == color;

    Color ballColor = Colors.white;
    switch (color) {
      case 'red':
        ballColor = Colors.red;
        break;
      case 'orange':
        ballColor = Colors.orange;
        break;
      case 'yellow':
        ballColor = Colors.yellow;
        break;
      case 'green':
        ballColor = Colors.green;
        break;
      case 'blue':
        ballColor = Colors.blue;
        break;
      case 'indigo':
        ballColor = Colors.indigo;
        break;
      case 'violet':
        ballColor = Colors.purple;
        break;
      case 'gold':
        ballColor = kGold;
        break;
      case 'pink':
        ballColor = Colors.pinkAccent;
        break;
      case 'mint':
        ballColor = Colors.tealAccent;
        break;
    }

    return ListTile(
      visualDensity: VisualDensity.compact,
      leading: Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          color: ballColor,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.black, width: 1.2),
        ),
      ),
      title: Text(
        name,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
      ),
      subtitle: isOwned
          ? Text(
              bonus,
              style: const TextStyle(fontSize: 10, color: Colors.green),
            )
          : Text(
              gpaws != null
                  ? '$gpaws GPAWS\n$bonus'
                  : '\$${price.toStringAsFixed(2)} USDT | ${(price * 8.0).toStringAsFixed(0)} DOGE\n$bonus',
              style: const TextStyle(fontSize: 10, color: kGold),
            ),
      trailing: isOwned
          ? ElevatedButton(
              onPressed:
                  isEquipped ? null : () => callbacks.onEquipBall(color),
              style: ElevatedButton.styleFrom(
                backgroundColor: isEquipped ? Colors.grey : kCharcoal,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(64, 30),
              ),
              child: Text(
                isEquipped ? 'Equipped' : 'Equip',
                style: const TextStyle(fontSize: 10, color: Colors.white),
              ),
            )
          : ElevatedButton(
              onPressed: () => gpaws != null
                  ? callbacks.onBuyGpawsBall(color, gpaws)
                  : callbacks.onBuyBall(color, price),
              style: ElevatedButton.styleFrom(
                backgroundColor: kGold,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(64, 30),
              ),
              child: const Text(
                'Buy',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                ),
              ),
            ),
    );
  }

  // ─── Tricks ───────────────────────────────────────────────────────────────
  Widget _buildTricksTab() {
    if (data.stage == 'egg') {
      return const Center(
        child: Text(
          'Tricks unlock at Baby stage!\n(Wait 2 days or use Admin controls)',
          textAlign: TextAlign.center,
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      );
    }
    return Center(
      child: SingleChildScrollView(
        child: Wrap(
          spacing: 10,
          runSpacing: 10,
          alignment: WrapAlignment.center,
          children: [
            _buildTrickButton(
              'Spin',
              Icons.rotate_right,
              1.0,
              '+10% Sponsor Bonus',
            ),
            _buildTrickButton(
              'Jump',
              Icons.arrow_upward,
              2.0,
              '+20% Sponsor Bonus',
            ),
            _buildTrickButton(
              'Roll Over',
              Icons.replay,
              3.0,
              '+30% Sponsor Bonus',
            ),
            _buildTrickButton(
              'Backflip',
              Icons.loop,
              5.0,
              '+50% Sponsor Bonus',
            ),
            _buildTrickButton(
              'Moonwalk',
              Icons.directions_walk,
              10.0,
              '+100% Sponsor Bonus',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTrickButton(
    String name,
    IconData icon,
    double price,
    String bonus,
  ) {
    final isOwned = data.ownedTricks.contains(name);
    return Tooltip(
      message: isOwned
          ? 'Perform $name'
          : 'Buy $name for \$$price USDT / ${price * 8.0} DOGE ($bonus)',
      child: ElevatedButton.icon(
        onPressed: () {
          if (isOwned) {
            callbacks.onPerformTrick(name);
          } else {
            callbacks.onBuyTrick(name, price);
          }
        },
        icon: Icon(isOwned ? icon : Icons.lock, size: 16),
        label: Text(isOwned ? name : 'Buy'),
        style: ElevatedButton.styleFrom(
          backgroundColor:
              isOwned ? kCharcoal : Colors.grey.shade700,
          foregroundColor: isOwned ? kGold : Colors.white,
        ),
      ),
    );
  }
}
