import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/session/session_cubit.dart';
import '../../data/models/business_model.dart';

class BusinessSwitcherDropdown extends StatelessWidget {
  const BusinessSwitcherDropdown({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SessionCubit, SessionState>(
      builder: (context, state) {
        final businesses = state.businesses;
        final selected = state.selectedBusiness;
        if (businesses.isEmpty) {
          return const Text('No workspace');
        }

        return DropdownButtonHideUnderline(
          child: DropdownButton<BusinessModel>(
            value: selected ?? businesses.first,
            borderRadius: BorderRadius.circular(12),
            items: [
              for (final b in businesses)
                DropdownMenuItem(
                  value: b,
                  child: Text(
                    b.name,
                    overflow: TextOverflow.ellipsis,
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
