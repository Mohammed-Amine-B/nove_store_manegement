import 'archive_sale_requests.dart';
import 'create_customer_sale_request.dart';
import 'create_sale_request.dart';
import 'sale.dart';

abstract interface class SaleTransactionService {
  Future<Sale> createNormalSale(CreateSaleRequest request);

  Future<Sale> createCustomerSale(CreateCustomerSaleRequest request);

  Future<Sale> addSaleToArchiveDate(AddArchiveSaleRequest request);

  Future<Sale> editArchivedSale(EditArchivedSaleRequest request);

  Future<Sale> cancelArchivedSale(CancelArchivedSaleRequest request);
}
