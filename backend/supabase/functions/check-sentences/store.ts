// The Store used in production: Supabase with the service role key.

import type { SupabaseClient } from "@supabase/supabase-js";
import type { CallLog, CheckClaim, Store } from "./check.ts";

export class SupabaseStore implements Store {
  constructor(private readonly client: SupabaseClient) {}

  async userIdForToken(token: string): Promise<string | null> {
    const { data, error } = await this.client.auth.getUser(token);
    if (error || !data.user) return null;
    return data.user.id;
  }

  async claim(userId: string, day: string): Promise<CheckClaim> {
    const { data, error } = await this.client.rpc("claim_sentence_check", { p_user_id: userId, p_day: day });
    if (error) throw new Error(`claim_sentence_check failed: ${error.code}`);
    return data as CheckClaim;
  }

  async finish(userId: string, day: string, checked: boolean): Promise<void> {
    const { error } = await this.client.rpc("finish_sentence_check", {
      p_user_id: userId,
      p_day: day,
      p_checked: checked,
    });
    if (error) throw new Error(`finish_sentence_check failed: ${error.code}`);
  }

  async logCall(log: CallLog): Promise<void> {
    const { error } = await this.client.from("ai_call_logs").insert({
      user_id: log.userId,
      function_name: "check-sentences",
      prompt_version: log.promptVersion,
      provider: log.provider,
      model: log.model,
      attempt: log.attempt,
      input_tokens: log.inputTokens,
      output_tokens: log.outputTokens,
      latency_ms: log.latencyMs,
      validation_result: log.validationResult,
      error_detail: log.errorDetail,
    });
    if (error) throw new Error(`ai_call_logs insert failed: ${error.code}`);
  }
}
