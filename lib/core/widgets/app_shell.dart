import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../config/app_routes.dart';
import '../../config/app_theme.dart';
import '../../features/categories/data/sqlite_category_repository.dart';
import '../../features/categories/presentation/categories_page.dart';
import '../../features/categories/presentation/cubit/category_cubit.dart';
import '../../features/customers/data/sqlite_customer_repository.dart';
import '../../features/customers/presentation/customers_page.dart';
import '../../features/customers/presentation/cubit/customer_cubit.dart';
import '../../features/products/data/sqlite_product_repository.dart';
import '../../features/products/presentation/products_page.dart';
import '../../features/products/presentation/cubit/product_cubit.dart';
import '../../features/sales/data/sqlite_sale_repository.dart';
import '../../features/sales/data/sqlite_sale_transaction_service.dart';
import '../../features/sales/presentation/cubit/archive_cubit.dart';
import '../../features/sales/presentation/cubit/sale_cubit.dart';
import '../../features/sales/presentation/sales_archive_page.dart';
import '../../features/sales/presentation/today_sales_page.dart';
import '../database/sqlite_database_service.dart';
import '../storage/app_paths.dart';
import 'app_sidebar.dart';
import 'app_top_bar.dart';
import 'page_header.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  String _activeRoute = AppRoutes.todaySales;
  late final SqliteDatabaseService _databaseService;
  late final SqliteCategoryRepository _categoryRepository;
  late final SqliteProductRepository _productRepository;
  late final SqliteSaleRepository _saleRepository;
  late final SqliteCustomerRepository _customerRepository;
  late final SqliteSaleTransactionService _saleTransactionService;

  static const _items = [
    AppNavigationItem(
      label: 'Today Sales',
      icon: Icons.analytics_outlined,
      route: AppRoutes.todaySales,
    ),
    AppNavigationItem(
      label: 'Products',
      icon: Icons.inventory_2_outlined,
      route: AppRoutes.products,
    ),
    AppNavigationItem(
      label: 'Categories',
      icon: Icons.category_outlined,
      route: AppRoutes.categories,
    ),
    AppNavigationItem(
      label: 'Sales Archive',
      icon: Icons.history,
      route: AppRoutes.salesArchive,
    ),
    AppNavigationItem(
      label: 'Customers',
      icon: Icons.group_outlined,
      route: AppRoutes.customers,
    ),
    AppNavigationItem(
      label: 'Settings',
      icon: Icons.settings_outlined,
      route: AppRoutes.settings,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _databaseService = SqliteDatabaseService(
      appPathService: const AppPathService(),
    );
    _categoryRepository = SqliteCategoryRepository(
      databaseService: _databaseService,
    );
    _productRepository = SqliteProductRepository(
      databaseService: _databaseService,
    );
    _saleRepository = SqliteSaleRepository(databaseService: _databaseService);
    _customerRepository = SqliteCustomerRepository(
      databaseService: _databaseService,
    );
    _saleTransactionService = SqliteSaleTransactionService(
      databaseService: _databaseService,
      saleRepository: _saleRepository,
    );
  }

  @override
  void dispose() {
    _databaseService.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Row(
        children: [
          AppSidebar(
            items: _items,
            activeRoute: _activeRoute,
            onRouteSelected: (route) => setState(() => _activeRoute = route),
          ),
          Expanded(
            child: Column(
              children: [
                const AppTopBar(),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: _contentForRoute(_activeRoute),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _contentForRoute(String route) {
    return switch (route) {
      AppRoutes.todaySales => BlocProvider(
        create: (_) => SaleCubit(
          repository: _saleRepository,
          transactionService: _saleTransactionService,
        )..loadTodaySales(),
        child: TodaySalesPage(productRepository: _productRepository),
      ),
      AppRoutes.products => BlocProvider(
        create: (_) =>
            ProductCubit(repository: _productRepository)..loadProducts(),
        child: ProductsPage(categoryRepository: _categoryRepository),
      ),
      AppRoutes.categories => BlocProvider(
        create: (_) =>
            CategoryCubit(repository: _categoryRepository)..loadCategories(),
        child: const CategoriesPage(),
      ),
      AppRoutes.salesArchive => BlocProvider(
        create: (_) => ArchiveCubit(repository: _saleRepository)..loadArchive(),
        child: SalesArchivePage(
          productRepository: _productRepository,
          transactionService: _saleTransactionService,
        ),
      ),
      AppRoutes.customers => RepositoryProvider.value(
        value: _customerRepository,
        child: BlocProvider(
          create: (_) =>
              CustomerCubit(repository: _customerRepository)..loadCustomers(),
          child: CustomersPage(
            productRepository: _productRepository,
            saleTransactionService: _saleTransactionService,
          ),
        ),
      ),
      AppRoutes.settings => const _PlaceholderPage(
        title: 'Settings',
        subtitle: 'Temporary placeholder for the Settings page.',
      ),
      _ => BlocProvider(
        create: (_) => SaleCubit(
          repository: _saleRepository,
          transactionService: _saleTransactionService,
        )..loadTodaySales(),
        child: TodaySalesPage(productRepository: _productRepository),
      ),
    };
  }
}

class _PlaceholderPage extends StatelessWidget {
  const _PlaceholderPage({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PageHeader(title: title, subtitle: subtitle),
        const SizedBox(height: 24),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.slate200),
          ),
          child: const Text(
            'Feature UI will be implemented in its feature phase.',
            style: TextStyle(color: AppTheme.slate500),
          ),
        ),
      ],
    );
  }
}
