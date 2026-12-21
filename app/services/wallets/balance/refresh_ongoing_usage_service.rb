# frozen_string_literal: true

module Wallets
  module Balance
    class RefreshOngoingUsageService < BaseService
      Result = BaseResult[:wallet]

      def initialize(wallet:, ongoing_usage_amount_cents:, skip_single_wallet_update: false)
        @wallet = wallet
        @ongoing_usage_amount_cents = ongoing_usage_amount_cents
        @skip_single_wallet_update = skip_single_wallet_update

        super
      end

      def call
        # The ongoing balance is derived from `balance_cents`, which charge and top-up writers mutate
        # concurrently. Reading the wallet, deriving the parameters and writing them back has to happen
        # under the wallet row lock; a reload alone still leaves a window for another writer to advance
        # `lock_version` (StaleObjectError) or to have its delta overwritten by stale derived values.
        wallet.with_lock do
          update_params = wallet_update_params

          Wallets::Balance::UpdateOngoingService.call(wallet:, update_params:, skip_single_wallet_update:).raise_if_error!
        end

        result.wallet = wallet
        result
      end

      private

      attr_reader :wallet, :ongoing_usage_amount_cents, :skip_single_wallet_update

      def wallet_update_params
        params = {
          ongoing_usage_balance_cents:,
          credits_ongoing_usage_balance:,
          ongoing_balance_cents:,
          credits_ongoing_balance:
        }

        if !wallet.depleted_ongoing_balance? && ongoing_balance_cents <= 0
          params[:depleted_ongoing_balance] = true
        elsif wallet.depleted_ongoing_balance? && ongoing_balance_cents.positive?
          params[:depleted_ongoing_balance] = false
        end

        params
      end

      def currency
        @currency ||= wallet.ongoing_balance.currency
      end

      def ongoing_usage_balance_cents
        ongoing_usage_amount_cents
      end

      def credits_ongoing_usage_balance
        ongoing_usage_balance_cents.to_f.fdiv(currency.subunit_to_unit).fdiv(wallet.rate_amount)
      end

      def ongoing_balance_cents
        @ongoing_balance_cents ||= wallet.balance_cents - ongoing_usage_balance_cents
      end

      def credits_ongoing_balance
        ongoing_balance_cents.to_f.fdiv(currency.subunit_to_unit).fdiv(wallet.rate_amount)
      end
    end
  end
end
