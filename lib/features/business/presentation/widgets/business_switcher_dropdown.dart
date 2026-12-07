import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/session/session_cubit.dart';
import '../../data/models/business_model.dart';

class BusinessSwitcherDropdown extends StatelessWidget {
  const BusinessSwitcherDropdown({
    super.key,
    this.expanded = false,
    this.style,
  });

  /// Fills the available width so long business names ellipsize instead of
  /// overflowing a rail, header slot, or settings card.
  final bool expanded;

  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SessionCubit, SessionState>(
      builder: (context, state) {
        final businesses = state.businesses;
        final selected = state.selectedBusiness;
        if (businesses.isEmpty) {
          return Text('No workspace', style: style);
        }

        return DropdownButtonHideUnderline(
          child: DropdownButton<BusinessModel>(
            value: selected ?? businesses.first,
            isExpanded: expanded,
            style: style,
            borderRadius: BorderRadius.circular(12),
            items: [
              for (final b in businesses)
                DropdownMenuItem(
                  value: b,
                  child: Text(
                    b.name,
                    overflow: TextOverflow.ellipsis,
                    style: style,
                  ),
                ),
            ],
            onChanged: (business) {
              if (business != null) {
                context.read<SessionCubit>().selectBusiness(business);
              }
            },
          ),
        );
      },
    );
  }
}
