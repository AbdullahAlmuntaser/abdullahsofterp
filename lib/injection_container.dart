import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:get_it/get_it.dart';
import 'core/auth/auth_provider.dart';
import 'core/services/audit_service.dart';
import 'core/services/permission_service.dart';
import 'core/services/app_config_service.dart';
import 'core/services/approval_workflow_service.dart';
import 'core/services/sales/loyalty_service.dart';
import 'core/services/accounting/accounting_service.dart';
import 'core/services/event_bus_service.dart';
import 'core/services/posting_engine.dart';
import 'core/services/accounting/financial_control_service.dart';
import 'core/services/security_service.dart';
import 'core/utils/drive_backup_service.dart';
import 'core/theme/theme_provider.dart';
import 'core/theme/locale_provider.dart';
import 'core/services/packaging_engine.dart';
import 'data/datasources/local/app_database.dart';
import 'core/services/inventory/inventory_costing_service.dart';
import 'core/services/inventory/inventory_service.dart';
import 'core/services/purchases/purchase_service.dart';

import 'core/services/sales/pricing_service.dart';
import 'core/services/transaction_engine.dart';
import 'core/services/communication_service.dart';
import 'core/services/production_service.dart';
import 'core/services/hr/hr_service.dart';
import 'core/services/notification_service.dart';
import 'core/services/dashboard_service.dart';
import 'core/services/hr/shift_service.dart';
import 'core/services/inventory/stock_transfer_service.dart';
import 'core/services/asset_service.dart';
import 'core/services/sales/return_service.dart';
import 'core/services/sales/quick_customer_service.dart';
import 'core/services/accounting/financial_closing_service.dart';
import 'core/services/system_auditor.dart';
import 'core/services/report_engine_service.dart';
import 'core/services/accounting/accounting_period_service.dart';
import 'core/services/analytics_service.dart';
import 'core/services/erp_data_service.dart';
import 'core/services/accounting/fixed_assets_service.dart';
import 'core/services/inventory/inventory_audit_service.dart';
import 'core/services/sales/invoice_service.dart';
import 'core/services/profitability_service.dart';

import 'core/services/pdf_service.dart';
import 'core/services/accounting/budget_service.dart';
import 'core/services/cash_management_service.dart';
import 'core/services/transfer_service.dart';
import 'core/services/sales/unified_statement_service.dart';
import 'core/services/hr/payroll_service.dart';
import 'core/services/accounting/currency_conversion_service.dart';
import 'core/services/accounting/zakat_service.dart';
import 'core/services/hr/eosb_service.dart';
import 'core/services/inventory/inventory_reservation_service.dart';
import 'core/services/multi_level_approval_service.dart';
import 'core/services/hr/leave_management_service.dart';
import 'core/services/hr/attendance_service.dart';
import 'core/services/accounting/withholding_tax_service.dart';
import 'core/services/inventory/serial_number_service.dart';
import 'core/services/sales/credit_note_service.dart';
import 'core/services/sales/sales_commission_service.dart';
import 'core/services/sales/proforma_service.dart';
import 'core/di/core_module.dart';
import 'core/di/accounting_module.dart';
import 'core/di/inventory_module.dart';
import 'core/di/purchase_module.dart';
import 'core/di/sales_module.dart';
import 'core/di/hr_module.dart';
import 'presentation/features/accounting/accounting_provider.dart';
import 'presentation/features/purchases/purchase_provider.dart';
import 'presentation/features/accounting/shifts_provider.dart';
import 'presentation/features/hr/hr_provider.dart';
import 'presentation/features/hr/payroll_provider.dart';
import 'presentation/features/inventory/stock_transfer_provider.dart';
import 'presentation/features/accounting/asset_provider.dart';
import 'presentation/features/customers/customer_statement_provider.dart';
import 'presentation/features/dashboard/dashboard_provider.dart';
import 'presentation/features/home/providers/command_center_provider.dart';
import 'presentation/features/pos/bloc/pos_bloc.dart';
import 'core/services/fast_access_service.dart';
import 'core/utils/cache_service.dart';
import 'core/utils/paginated_query.dart';
import 'presentation/features/products/products_provider.dart';
import 'presentation/features/accounting/zakat_provider.dart';
import 'presentation/features/hr/eosb_provider.dart';
import 'presentation/features/sales/proforma_provider.dart';
import 'presentation/features/sales/credit_note_provider.dart';
import 'presentation/features/sales/commission_provider.dart';
import 'presentation/features/accounting/wht_provider.dart';
import 'presentation/features/hr/attendance_provider.dart';
import 'presentation/features/hr/leave_provider.dart';
import 'presentation/features/inventory/serial_number_provider.dart';
import 'package:supermarket/core/exceptions/app_exception.dart';

final sl = GetIt.instance;

Future<void> initDatabase() async {
  debugPrint("DI: ==== Opening Database ====");
  try {
    if (sl.isRegistered<AppDatabase>()) {
      debugPrint("DI: Database already registered");
      return;
    }

    debugPrint("DI: Getting database encryption key...");
    final key = await SecurityService.getDatabaseKey();
    AppDatabase.encryptionKey = key;
    debugPrint("DI: Encryption key is set (${key.length} chars)");

    debugPrint("DI: Creating AppDatabase instance...");
    final database = AppDatabase();
    debugPrint("DI: AppDatabase instance created.");

    debugPrint("DI: Registering AppDatabase in GetIt...");
    sl.registerLazySingleton<AppDatabase>(() => database);
    debugPrint("DI: Database opened successfully");
  } catch (e, stack) {
    debugPrint("DI: Database opening error: $e");
    debugPrintStack(stackTrace: stack);

    final err = e.toString();
    if (err.contains('NO_SQLCIPHER')) {
      debugPrint(
          "DI: CRITICAL - SQLCipher library not available. "
          "Database encryption is required but the native library is missing. "
          "Ensure sqlcipher_flutter_libs is properly included.");
    } else if (err.contains('CRITICAL')) {
      debugPrint(
          "DI: CRITICAL - Encryption key initialization failed. "
          "The app cannot safely open the encrypted database.");
    } else if (err.contains('code 26') ||
        err.contains('file is not a database') ||
        err.contains('DATABASE_ENCRYPTION_ERROR') ||
        err.contains('SqliteException')) {
      debugPrint(
          "DI: Database encryption/decryption error. "
          "The database file is preserved for debugging. "
          "Error: $e");
    }

    rethrow;
  }
}

Future<void> initServices() async {
  debugPrint("DI: ==== Initializing Services ====");
  try {
    // FIX: Removed broad early return that prevented re-initialization.
    // Instead, each registration is made idempotent below.

    // Register Core Module only if EventBusService is not already registered.
    // EventBusService is the first service registered in registerCoreModule(),
    // so checking it prevents re-registering all core services.
    if (!sl.isRegistered<EventBusService>()) {
      debugPrint("DI: Registering Core Module...");
      registerCoreModule(sl);
      debugPrint("DI: Core Module registered.");
    } else {
      debugPrint("DI: Core Module already registered, skipping.");
    }

    // Register LocaleProvider early since it depends on AppConfigService from core module
    // Make registration idempotent - only register if not already registered
    if (!sl.isRegistered<LocaleProvider>()) {
      debugPrint("DI: Registering LocaleProvider...");
      sl.registerLazySingleton<LocaleProvider>(
        () => LocaleProvider(sl<AppConfigService>()),
      );
      debugPrint("DI: LocaleProvider registered.");
    } else {
      debugPrint("DI: LocaleProvider already registered, skipping.");
    }

    // Register Accounting Module only if not already registered
    if (!sl.isRegistered<AccountingService>()) {
      debugPrint("DI: Registering Accounting Module...");
      registerAccountingModule(sl);
      debugPrint("DI: Accounting Module registered.");
    } else {
      debugPrint("DI: Accounting Module already registered, skipping.");
    }

    // Register Inventory Module only if not already registered
    if (!sl.isRegistered<InventoryService>()) {
      debugPrint("DI: Registering Inventory Module...");
      registerInventoryModule(sl);
      debugPrint("DI: Inventory Module registered.");
    } else {
      debugPrint("DI: Inventory Module already registered, skipping.");
    }

    debugPrint("DI: Initializing TransactionEngine...");
    if (!sl.isRegistered<SerialNumberService>()) {
      sl.registerLazySingleton<SerialNumberService>(
          () => SerialNumberService(sl<AppDatabase>()));
    }
    sl<TransactionEngine>().setSerialNumberService(sl<SerialNumberService>());
    debugPrint("DI: TransactionEngine initialized.");

    // Register Purchase Module only if not already registered
    if (!sl.isRegistered<PurchaseService>()) {
      debugPrint("DI: Registering Purchase Module...");
      registerPurchaseModule(sl);
      debugPrint("DI: Purchase Module registered.");
    } else {
      debugPrint("DI: Purchase Module already registered, skipping.");
    }

    // Register Sales Module only if not already registered
    if (!sl.isRegistered<LoyaltyService>()) {
      debugPrint("DI: Registering Sales Module...");
      registerSalesModule(sl);
      debugPrint("DI: Sales Module registered.");
    } else {
      debugPrint("DI: Sales Module already registered, skipping.");
    }

    // Register HR Module only if not already registered
    if (!sl.isRegistered<HRService>()) {
      debugPrint("DI: Registering HR Module...");
      registerHRModule(sl);
      debugPrint("DI: HR Module registered.");
    } else {
      debugPrint("DI: HR Module already registered, skipping.");
    }

    final db = sl<AppDatabase>();

    debugPrint("DI: Registering services not in modules...");
    // NOTE: AutoBreakService is registered in hr_module.dart
    // NOTE: LoyaltyService is registered in sales_module.dart

    if (!sl.isRegistered<DriveBackupService>()) {
      sl.registerLazySingleton<DriveBackupService>(() => DriveBackupService(db));
    }
    if (!sl.isRegistered<AssetService>()) {
      sl.registerLazySingleton<AssetService>(() => AssetService(db));
    }
    if (!sl.isRegistered<CommunicationService>()) {
      sl.registerLazySingleton<CommunicationService>(() => CommunicationService());
    }
    if (!sl.isRegistered<ProductionService>()) {
      sl.registerLazySingleton<ProductionService>(() => ProductionService(db));
    }
    if (!sl.isRegistered<SystemAuditor>()) {
      sl.registerLazySingleton<SystemAuditor>(() => SystemAuditor(db));
    }
    if (!sl.isRegistered<ErpDataService>()) {
      sl.registerLazySingleton<ErpDataService>(
        () => ErpDataService(db, sl<InventoryCostingService>()),
      );
    }
    if (!sl.isRegistered<ProfitabilityService>()) {
      sl.registerLazySingleton<ProfitabilityService>(
        () => ProfitabilityService(db),
      );
    }
    // NOTE: PdfInvoiceService is registered in core_module.dart
    if (!sl.isRegistered<FastAccessService>()) {
      sl.registerLazySingleton<FastAccessService>(() => FastAccessService());
    }
    if (!sl.isRegistered<CacheService>()) {
      sl.registerLazySingleton<CacheService>(() => CacheService());
    }
    if (!sl.isRegistered<PaginatedQuery>()) {
      sl.registerLazySingleton<PaginatedQuery>(
          () => PaginatedQuery(sl<AppDatabase>()));
    }
    if (!sl.isRegistered<MultiLevelApprovalService>()) {
      sl.registerLazySingleton<MultiLevelApprovalService>(
        () => MultiLevelApprovalService(sl<AppConfigService>()),
      );
    }
    // NOTE: EndOfServiceBenefitService is registered in hr_module.dart
    // Register missing ChangeNotifier providers
    if (!sl.isRegistered<CreditNoteProvider>()) {
      sl.registerLazySingleton<CreditNoteProvider>(
        () => CreditNoteProvider(sl<CreditNoteService>()),
      );
    }
    if (!sl.isRegistered<WhtProvider>()) {
      sl.registerLazySingleton<WhtProvider>(
        () => WhtProvider(sl<WithholdingTaxService>()),
      );
    }
    if (!sl.isRegistered<CommissionProvider>()) {
      sl.registerLazySingleton<CommissionProvider>(
        () => CommissionProvider(sl<SalesCommissionService>(), db),
      );
    }
    if (!sl.isRegistered<AttendanceProvider>()) {
      sl.registerLazySingleton<AttendanceProvider>(
        () => AttendanceProvider(sl<AttendanceService>()),
      );
    }
    if (!sl.isRegistered<LeaveProvider>()) {
      sl.registerLazySingleton<LeaveProvider>(
        () => LeaveProvider(sl<LeaveManagementService>()),
      );
    }
    if (!sl.isRegistered<SerialNumberProvider>()) {
      sl.registerLazySingleton<SerialNumberProvider>(
        () => SerialNumberProvider(sl<SerialNumberService>(), db),
      );
    }

    debugPrint("DI: Registering providers...");
    if (!sl.isRegistered<AuthProvider>()) {
      sl.registerLazySingleton<AuthProvider>(
        () => AuthProvider(db, sl<PermissionService>(), sl<SecurityService>()),
      );
    }
    if (!sl.isRegistered<ThemeProvider>()) {
      sl.registerLazySingleton<ThemeProvider>(() => ThemeProvider());
    }
    if (!sl.isRegistered<CommandCenterProvider>()) {
      sl.registerLazySingleton<CommandCenterProvider>(
        () => CommandCenterProvider(
          db,
          sl<FastAccessService>(),
        ),
      );
    }
    if (!sl.isRegistered<ProductsProvider>()) {
      sl.registerFactory<ProductsProvider>(() => ProductsProvider(db));
    }
    if (!sl.isRegistered<AccountingProvider>()) {
      sl.registerFactory<AccountingProvider>(
          () => AccountingProvider(db, sl<AccountingService>()));
    }
    if (!sl.isRegistered<PurchaseProvider>()) {
      sl.registerFactory<PurchaseProvider>(
        () => PurchaseProvider(db, sl<PurchaseService>()),
      );
    }
    if (!sl.isRegistered<ShiftProvider>()) {
      sl.registerFactory<ShiftProvider>(
        () => ShiftProvider(sl<ShiftService>()),
      );
    }
    if (!sl.isRegistered<HRProvider>()) {
      sl.registerFactory<HRProvider>(() => HRProvider(sl<HRService>()));
    }
    if (!sl.isRegistered<PayrollProvider>()) {
      sl.registerFactory<PayrollProvider>(
        () => PayrollProvider(sl<HRService>(), sl<PayrollService>()),
      );
    }
    if (!sl.isRegistered<StockTransferProvider>()) {
      sl.registerFactory<StockTransferProvider>(
        () => StockTransferProvider(sl<StockTransferService>()),
      );
    }
    if (!sl.isRegistered<AssetProvider>()) {
      sl.registerFactory<AssetProvider>(
        () => AssetProvider(sl<AssetService>()),
      );
    }
    if (!sl.isRegistered<CustomerStatementProvider>()) {
      sl.registerFactory<CustomerStatementProvider>(
        () => CustomerStatementProvider(),
      );
    }
    if (!sl.isRegistered<DashboardProvider>()) {
      sl.registerFactory<DashboardProvider>(() => DashboardProvider(db));
    }
    if (!sl.isRegistered<PosBloc>()) {
      sl.registerFactory<PosBloc>(
        () => PosBloc(db, sl<PricingService>(), sl<TransactionEngine>(),
            sl<PackagingEngine>(), loyaltyService: sl<LoyaltyService>()),
      );
    }
    debugPrint("DI: Seeding default accounts...");
    try {
      await sl<AccountingService>().seedDefaultAccounts();
      debugPrint("DI: Default accounts seeded.");
    } catch (e) {
      debugPrint("DI: Error seeding accounts (non-fatal): $e");
    }

    debugPrint("DI: Providers registered");

    debugPrint("DI: ==== Services Initialization Complete ====");

    _validateCriticalRegistrations();
  } catch (e, stack) {
    debugPrint("DI: Services initialization error: $e");
    debugPrintStack(stackTrace: stack);
    rethrow;
  }
}

void _validateCriticalRegistrations() {
  final missing = <String>[];
  void check<T extends Object>() {
    if (!sl.isRegistered<T>()) {
      missing.add(T.toString());
    }
  }

  check<AppDatabase>();
  check<EventBusService>();
  check<AuditService>();
  check<AppConfigService>();
  check<SecurityService>();
  check<PermissionService>();
  check<ApprovalWorkflowService>();
  check<TransactionEngine>();
  check<PostingEngine>();
  check<InventoryCostingService>();
  check<PackagingEngine>();
  check<AuthProvider>();
  check<ThemeProvider>();
  check<LocaleProvider>();

  if (missing.isNotEmpty) {
    final names = missing.join(', ');
    debugPrint('CRITICAL: Missing registered services: $names');
    throw BusinessException(
      message: 'GetIt validation failed — the following services are not registered: $names. '
      'Check the registration order in initServices() and module files.',
    );
  }

  debugPrint("DI: All critical services validated successfully.");
}

List<SingleChildWidget> buildAppProviders() {
  return [
    Provider<AppDatabase>.value(value: sl<AppDatabase>()),
    Provider<AccountingService>.value(value: sl<AccountingService>()),
    Provider<DashboardService>.value(value: sl<DashboardService>()),
    Provider<ApprovalWorkflowService>.value(
      value: sl<ApprovalWorkflowService>(),
    ),
    Provider<LoyaltyService>.value(value: sl<LoyaltyService>()),
    ChangeNotifierProvider<NotificationService>.value(
      value: sl<NotificationService>(),
    ),
    ChangeNotifierProvider<ThemeProvider>.value(value: sl<ThemeProvider>()),
    ChangeNotifierProvider<LocaleProvider>.value(value: sl<LocaleProvider>()),
    ChangeNotifierProvider<AuthProvider>.value(value: sl<AuthProvider>()),
    ChangeNotifierProvider<FastAccessService>.value(
        value: sl<FastAccessService>()),
    ChangeNotifierProvider<AccountingProvider>(
      create: (_) => sl<AccountingProvider>(),
    ),
    ChangeNotifierProvider<ProductsProvider>(
      create: (_) => sl<ProductsProvider>(),
    ),
    ChangeNotifierProvider<PurchaseProvider>(
      create: (_) => sl<PurchaseProvider>(),
    ),
    ChangeNotifierProvider<ShiftProvider>(
      create: (_) => sl<ShiftProvider>(),
    ),
    ChangeNotifierProvider<HRProvider>(
      create: (_) => sl<HRProvider>(),
    ),
    ChangeNotifierProvider<PayrollProvider>(
      create: (_) => sl<PayrollProvider>(),
    ),
    ChangeNotifierProvider<StockTransferProvider>(
      create: (_) => sl<StockTransferProvider>(),
    ),
    ChangeNotifierProvider<AssetProvider>(
      create: (_) => sl<AssetProvider>(),
    ),

    ChangeNotifierProvider<CustomerStatementProvider>(
      create: (_) => sl<CustomerStatementProvider>(),
    ),
    ChangeNotifierProvider<DashboardProvider>(
      create: (_) => sl<DashboardProvider>(),
    ),
    ChangeNotifierProvider<CommandCenterProvider>(
      create: (_) => sl<CommandCenterProvider>(),
    ),
    Provider<ReturnService>.value(value: sl<ReturnService>()),
    Provider<QuickCustomerService>.value(value: sl<QuickCustomerService>()),
    Provider<FinancialClosingService>.value(
      value: sl<FinancialClosingService>(),
    ),
    Provider<SystemAuditor>.value(value: sl<SystemAuditor>()),
    Provider<ReportEngineService>.value(value: sl<ReportEngineService>()),
    // Provide additional services that were not previously provided
    Provider<AccountingPeriodService>.value(
      value: sl<AccountingPeriodService>(),
    ),
    Provider<AnalyticsService>.value(value: sl<AnalyticsService>()),
    Provider<AuditService>.value(value: sl<AuditService>()),
    Provider<ErpDataService>.value(value: sl<ErpDataService>()),
    Provider<FixedAssetsService>.value(value: sl<FixedAssetsService>()),
    Provider<InventoryAuditService>.value(value: sl<InventoryAuditService>()),
    Provider<InvoiceService>.value(value: sl<InvoiceService>()),
    Provider<ProfitabilityService>.value(value: sl<ProfitabilityService>()),
    Provider<PdfInvoiceService>.value(value: sl<PdfInvoiceService>()),
    // Add missing providers for services that were registered but not provided
    Provider<FinancialControlService>.value(
        value: sl<FinancialControlService>()),
    // Provide BudgetService and PayrollService
    Provider<BudgetService>.value(value: sl<BudgetService>()),
    Provider<PayrollService>.value(value: sl<PayrollService>()),
    Provider<PackagingEngine>.value(value: sl<PackagingEngine>()),
    Provider<CurrencyConversionService>.value(
        value: sl<CurrencyConversionService>()),
    Provider<LeaveManagementService>.value(
        value: sl<LeaveManagementService>()),
    Provider<AttendanceService>.value(value: sl<AttendanceService>()),
    Provider<WithholdingTaxService>.value(value: sl<WithholdingTaxService>()),
    Provider<SerialNumberService>.value(value: sl<SerialNumberService>()),
    Provider<CreditNoteService>.value(value: sl<CreditNoteService>()),
    Provider<SalesCommissionService>.value(
        value: sl<SalesCommissionService>()),
    Provider<ZakatService>.value(value: sl<ZakatService>()),
    Provider<EndOfServiceBenefitService>.value(
        value: sl<EndOfServiceBenefitService>()),
    Provider<InventoryReservationService>.value(
        value: sl<InventoryReservationService>()),
    Provider<MultiLevelApprovalService>.value(
      value: sl<MultiLevelApprovalService>()),
    ChangeNotifierProvider<ZakatProvider>(
      create: (_) => ZakatProvider(sl<ZakatService>()),
    ),
    ChangeNotifierProvider<EOSBProvider>(
      create: (_) => EOSBProvider(sl<EndOfServiceBenefitService>(), sl<AppDatabase>()),
    ),
    ChangeNotifierProvider<ProformaProvider>(
      create: (_) => ProformaProvider(sl<ProformaService>()),
    ),
    // Missing service providers (Fix 4)
    Provider<TransferService>.value(value: sl<TransferService>()),
    Provider<CashManagementService>.value(value: sl<CashManagementService>()),
    Provider<EventBusService>.value(value: sl<EventBusService>()),
    Provider<HRService>.value(value: sl<HRService>()),
    Provider<ProductionService>.value(value: sl<ProductionService>()),
    Provider<UnifiedStatementService>.value(value: sl<UnifiedStatementService>()),
    // Missing ChangeNotifier providers (Fix 5)
    ChangeNotifierProvider<CreditNoteProvider>(
      create: (_) => sl<CreditNoteProvider>(),
    ),
    ChangeNotifierProvider<WhtProvider>(
      create: (_) => sl<WhtProvider>(),
    ),
    ChangeNotifierProvider<CommissionProvider>(
      create: (_) => sl<CommissionProvider>(),
    ),
    ChangeNotifierProvider<AttendanceProvider>(
      create: (_) => sl<AttendanceProvider>(),
    ),
    ChangeNotifierProvider<LeaveProvider>(
      create: (_) => sl<LeaveProvider>(),
    ),
    ChangeNotifierProvider<SerialNumberProvider>(
      create: (_) => sl<SerialNumberProvider>(),
    ),
  ];
}

Future<void> init() async {
  await initDatabase();
  await initServices();
}
