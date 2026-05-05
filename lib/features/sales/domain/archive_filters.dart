enum ArchiveSaleStatusFilter { all, active, cancelled }

class ArchiveFilters {
  const ArchiveFilters({
    this.query = '',
    this.status = ArchiveSaleStatusFilter.all,
  });

  final String query;
  final ArchiveSaleStatusFilter status;

  ArchiveFilters copyWith({String? query, ArchiveSaleStatusFilter? status}) {
    return ArchiveFilters(
      query: query ?? this.query,
      status: status ?? this.status,
    );
  }
}
