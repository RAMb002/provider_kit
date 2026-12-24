import 'package:cubit_kit/cubit_kit.dart';
import 'package:cubit_kit_example/data/models.dart';
import 'package:cubit_kit_example/widgets/delivery_widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

final class DeliveryOptionSelected {
  const DeliveryOptionSelected(this.option);

  final DeliveryOption option;
}

/// Holds the delivery option, and changes it in response to an event.
class DeliveryBloc extends SourceBloc<DeliveryOptionSelected, DeliveryOption> {
  DeliveryBloc() : super(DeliveryOption.standard) {
    on<DeliveryOptionSelected>((event, emit) => emit(event.option));
  }
}

/// `SourceBloc`: a regular `Bloc` that the state widgets can listen to.
class DeliveryOptionsExample extends StatelessWidget {
  const DeliveryOptionsExample({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => DeliveryBloc(),
      child: StateBuilder(
        source: (context) => context.source<DeliveryBloc>(),
        builder: (context, option, child) => ListView(
          children: [
            DeliveryOptionPicker(
              selected: option,
              onChanged: (option) => context.read<DeliveryBloc>().add(
                DeliveryOptionSelected(option),
              ),
            ),
            OrderTotalCard(subtotal: 84.50, option: option),
          ],
        ),
      ),
    );
  }
}
