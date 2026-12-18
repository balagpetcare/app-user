# Farm feeding

The home screen opens `FeedManagementScreen`. It uses the authenticated mobile API through `AuthApi` and reuses the app’s Material 3 dashboard panels and actions.

The flow includes the account feed library, current ration analysis and qualified alternatives, individual and section ration saves, batch weighing charts, stock movements and daily feeding confirmation. A current measured weight is required by the backend for ration analysis. Section mixes take priority over individual plans in daily feeding.

The widget tests use a transport fixture. Live staging API and database acceptance testing remains pending.
