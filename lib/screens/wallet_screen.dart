import 'package:flutter/material.dart';

import '../app.dart';
import '../config.dart';
import '../models.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../utils/input_formatters.dart';
import '../widgets/common.dart';

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  late Future<WalletSnapshot> _future;
  bool _started = false;
  final _cardCtrl = TextEditingController();
  final _holderCtrl = TextEditingController();
  bool _ownershipAccepted = false;
  bool _submitting = false;
  String? _error;
  String? _holderError;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _future = _load();
  }

  @override
  void dispose() {
    _cardCtrl.dispose();
    _holderCtrl.dispose();
    super.dispose();
  }

  Future<WalletSnapshot> _load() async {
    final repo = AppScope.of(context).repo;
    final results = await Future.wait<dynamic>([
      repo.fetchAvailableBalance(),
      repo.fetchPayouts(),
      repo.fetchProfile(),
    ]);
    final profile = results[2] as ProfileInfo?;
    final profileName = (profile?.fullName ?? '').trim();
    if (_holderCtrl.text.trim().isEmpty && profileName.isNotEmpty) {
      _holderCtrl.text = profileName;
    }
    return WalletSnapshot(
      balance: results[0] as int,
      payouts: results[1] as List<PayoutInfo>,
    );
  }

  Future<void> _refresh() async {
    final future = _load();
    setState(() {
      _future = future;
    });
    try {
      await future;
    } catch (_) {
      // خطا در FutureBuilder نمایش داده می‌شود.
    }
  }

  void _retry() {
    final future = _load();
    setState(() {
      _future = future;
    });
  }

  Future<void> _submitPayout(int balance) async {
    FocusScope.of(context).unfocus();
    final holder = _holderCtrl.text.trim();
    if (holder.length < 2) {
      setState(
        () => _holderError = 'نام و نام خانوادگی صاحب حساب را وارد کن.',
      );
      return;
    }
    final card = digitsOnly(_cardCtrl.text);
    if (!isValidCardNumber(card)) {
      setState(
        () => _error = 'شماره کارت ۱۶ رقمی معتبر نیست. دوباره بررسی کن.',
      );
      return;
    }
    if (!_ownershipAccepted) {
      setState(
        () => _error =
            'برای ثبت برداشت باید تیک «کارت به نام خودم است» را بزنی.',
      );
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('تأیید درخواست برداشت'),
        content: Text(
          'مبلغ ${formatToman(balance)} به کارت ${maskCardFa(card)} به نام «$holder» واریز می‌شود.\n\n'
          'آیا از نام صاحب حساب و شماره کارت مطمئن هستی؟ کارت باید به نام خودت باشد.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('انصراف'),
          ),
          ElevatedButton(
            key: const Key('confirmWithdrawButton'),
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(120, 46),
              padding: const EdgeInsets.symmetric(horizontal: 18),
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('تأیید برداشت'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await AppScope.of(context).repo.requestPayout(card, holderName: holder);
      if (!mounted) return;
      _cardCtrl.clear();
      _ownershipAccepted = false;
      AppSnack.show(context, 'درخواست برداشت ثبت شد و در انتظار پرداخت است.');
      final future = _load();
      setState(() {
        _future = future;
      });
      await future;
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<WalletSnapshot>(
      future: _future,
      builder: (context, snapshot) {
        final data = snapshot.data;
        return RefreshIndicator(
          color: AppColors.primary,
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
            children: [
              Text('کیف پول', style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 3),
              Text(
                'موجودی پاداش‌ها و درخواست‌های برداشت',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 18),
              if (snapshot.connectionState == ConnectionState.waiting)
                const LoadingView()
              else if (snapshot.hasError)
                ErrorView(
                  message: friendlyError(snapshot.error!),
                  onRetry: _retry,
                )
              else if (data != null) ...[
                _BalanceHero(balance: data.balance),
                const SizedBox(height: 16),
                if (data.balance >= AppConfig.minWithdrawToman)
                  _WithdrawForm(
                    balance: data.balance,
                    controller: _cardCtrl,
                    holderController: _holderCtrl,
                    ownershipAccepted: _ownershipAccepted,
                    submitting: _submitting,
                    error: _error,
                    holderError: _holderError,
                    onChanged: () {
                      if (_error != null || _holderError != null) {
                        setState(() {
                          _error = null;
                          _holderError = null;
                        });
                      }
                    },
                    onOwnershipChanged: (value) {
                      if (_ownershipAccepted == value) return;
                      setState(() {
                        _ownershipAccepted = value;
                        _error = null;
                      });
                    },
                    onSubmit: () => _submitPayout(data.balance),
                  )
                else
                  InfoBanner(
                    key: const Key('belowMinimumBanner'),
                    text:
                        'برداشت وقتی فعال می‌شود که موجودی قابل برداشت به حداقل ${formatToman(AppConfig.minWithdrawToman)} برسد. '
                        '${formatToman(AppConfig.minWithdrawToman - data.balance)} تا حداقل برداشت باقی مانده است.',
                    icon: Icons.lock_clock_outlined,
                    foreground: AppColors.warn,
                    background: AppColors.warnSoft,
                  ),
                const SizedBox(height: 22),
                const SectionTitle(title: 'تاریخچه برداشت‌ها'),
                if (data.payouts.isEmpty)
                  const EmptyView(
                    icon: Icons.account_balance_wallet_outlined,
                    title: 'هنوز برداشتی نداشته‌ای',
                    message: 'درخواست‌های برداشت پس از ثبت، اینجا نمایش داده می‌شوند.',
                  )
                else
                  for (var i = 0; i < data.payouts.length; i++)
                    Padding(
                      padding: EdgeInsets.only(
                        bottom: i == data.payouts.length - 1 ? 0 : 10,
                      ),
                      child: _PayoutCard(payout: data.payouts[i]),
                    ),
                const SizedBox(height: 18),
                const InfoBanner(
                  text:
                      'پرداخت‌ها به‌صورت دستی توسط تیم جایزک به کارت خودت انجام می‌شود. '
                      'کارت باید به نام صاحب حساب باشد و پس از ثبت پرداخت، شماره پیگیری اینجا نمایش داده می‌شود.',
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _BalanceHero extends StatelessWidget {
  const _BalanceHero({required this.balance});

  final int balance;

  @override
  Widget build(BuildContext context) {
    final canWithdraw = balance >= AppConfig.minWithdrawToman;
    final progress = (balance / AppConfig.minWithdrawToman).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFF8A1F), Color(0xFFFF5A00)],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.26),
            blurRadius: 26,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'موجودی قابل برداشت',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.white.withValues(alpha: 0.9),
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  canWithdraw ? 'آماده برداشت' : 'در حال جمع‌آوری',
                  style: const TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            formatToman(balance),
            key: const Key('walletBalanceText'),
            style: const TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 28,
              fontWeight: FontWeight.w900,
              color: Colors.white,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: Colors.white.withValues(alpha: 0.25),
              valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'حداقل مبلغ برداشت: ${formatToman(AppConfig.minWithdrawToman)}',
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 11.5,
              color: Colors.white.withValues(alpha: 0.88),
            ),
          ),
        ],
      ),
    );
  }
}

class _WithdrawForm extends StatelessWidget {
  const _WithdrawForm({
    required this.balance,
    required this.controller,
    required this.holderController,
    required this.ownershipAccepted,
    required this.submitting,
    required this.error,
    required this.holderError,
    required this.onChanged,
    required this.onOwnershipChanged,
    required this.onSubmit,
  });

  final int balance;
  final TextEditingController controller;
  final TextEditingController holderController;
  final bool ownershipAccepted;
  final bool submitting;
  final String? error;
  final String? holderError;
  final VoidCallback onChanged;
  final ValueChanged<bool> onOwnershipChanged;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.credit_card_rounded,
                  color: AppColors.primaryDark,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('درخواست برداشت', style: textTheme.titleMedium),
                    Text(
                      'کل موجودی قابل برداشت به کارت واریز می‌شود.',
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'نام و نام خانوادگی صاحب حساب',
            style: textTheme.labelLarge?.copyWith(fontSize: 13),
          ),
          const SizedBox(height: 8),
          TextField(
            key: const Key('holderNameField'),
            controller: holderController,
            enabled: !submitting,
            textInputAction: TextInputAction.next,
            onChanged: (_) => onChanged(),
            decoration: InputDecoration(
              hintText: 'مثلاً علی رضایی',
              prefixIcon: const Padding(
                padding: EdgeInsets.only(right: 14, left: 8),
                child: Icon(
                  Icons.person_outline_rounded,
                  color: AppColors.primaryDark,
                  size: 21,
                ),
              ),
              prefixIconConstraints: const BoxConstraints(minWidth: 48),
              errorText: holderError,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'شماره کارت بانکی (۱۶ رقم)',
            style: textTheme.labelLarge?.copyWith(fontSize: 13),
          ),
          const SizedBox(height: 8),
          TextField(
            key: const Key('cardNumberField'),
            controller: controller,
            enabled: !submitting,
            keyboardType: TextInputType.number,
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.left,
            inputFormatters: const [DigitsInputFormatter(maxLength: 16)],
            onChanged: (_) => onChanged(),
            decoration: InputDecoration(
              hintText: '6037 0000 0000 0000',
              prefixIcon: const Padding(
                padding: EdgeInsets.only(right: 14, left: 8),
                child: Icon(
                  Icons.credit_card_rounded,
                  color: AppColors.primaryDark,
                  size: 21,
                ),
              ),
              prefixIconConstraints: const BoxConstraints(minWidth: 48),
              errorText: error,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(
                Icons.info_outline_rounded,
                size: 15,
                color: AppColors.muted,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'کارت باید به نام خودت باشد. مبلغ قابل برداشت: ${formatToman(balance)}',
                  style: textTheme.bodySmall?.copyWith(fontSize: 11.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          CheckboxListTile(
            key: const Key('cardOwnershipCheck'),
            value: ownershipAccepted,
            onChanged: submitting
                ? null
                : (value) => onOwnershipChanged(value ?? false),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            dense: true,
            activeColor: AppColors.primary,
            title: Text(
              'این شماره کارت به نام خودم است و مسئولیت صحت آن با من است',
              style: textTheme.bodySmall?.copyWith(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.ink,
              ),
            ),
          ),
          const SizedBox(height: 10),
          PrimaryButton(
            key: const Key('withdrawButton'),
            label: 'ثبت درخواست برداشت',
            icon: Icons.account_balance_wallet_outlined,
            loading: submitting,
            onPressed: submitting || !ownershipAccepted ? null : onSubmit,
          ),
        ],
      ),
    );
  }
}

class _PayoutCard extends StatelessWidget {
  const _PayoutCard({required this.payout});

  final PayoutInfo payout;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final status = payoutStatusMeta(payout.status);
    return AppCard(
      key: Key('payout_${payout.id}'),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  formatToman(payout.amount),
                  style: textTheme.titleMedium?.copyWith(fontSize: 15),
                ),
              ),
              StatusBadge(meta: status, compact: true),
            ],
          ),
          const SizedBox(height: 7),
          Row(
            children: [
              const Icon(
                Icons.credit_card_rounded,
                size: 16,
                color: AppColors.muted,
              ),
              const SizedBox(width: 6),
              Text(
                'کارت •••• ${payout.cardLast4 == null ? '----' : toFaDigits(payout.cardLast4!)}',
                style: textTheme.bodySmall,
              ),
              const Spacer(),
              Text(
                formatJalaliDate(payout.createdAt),
                style: textTheme.bodySmall,
              ),
            ],
          ),
          if (payout.accountHolder != null &&
              payout.accountHolder!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(
                  Icons.person_outline_rounded,
                  size: 16,
                  color: AppColors.muted,
                ),
                const SizedBox(width: 6),
                Text(
                  'صاحب حساب: ${payout.accountHolder}',
                  style: textTheme.bodySmall,
                ),
              ],
            ),
          ],
          if (payout.paymentReference != null &&
              payout.paymentReference!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: AppColors.successSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'شماره پیگیری واریز: ${payout.paymentReference}',
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.success,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
