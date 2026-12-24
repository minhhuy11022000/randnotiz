// The Store used in production: Supabase with the service role key.
// Every query filters by user explicitly, because the service role bypasses RLS.

import type { SupabaseClient } from "@supabase/supabase-js";
import type { CallLog, EntryRecord, ErrorEventInput, PromptVersion, Store, TurnClaim } from "./correct.ts";
import type { CorrectionResult } from "./schema.ts";

export class SupabaseStore implements Store {
  constructor(private readonly client: SupabaseClient, private readonly functionName: string) {}

  async userIdForToken(token: string): Promise<string | null> {
    const { data, error } = await this.client.auth.getUser(token);
    if (error || !data.user) return null;
    return data.user.id;
  }

  async loadEntry(entryId: string, userId: string): Promise<EntryRecord | null> {
    const { data, error } = await this.client
      .from("entries")
      .select("id, user_id, original_text, input_method, updated_at")
      .eq("id", entryId)
      .eq("user_id", userId)
      .maybeSingle();
    if (error) throw new Error(`loadEntry failed: ${error.code}`);
    if (!data) return null;
    return {
      id: data.id,
      userId: data.user_id,
      originalText: data.original_text,
      inputMethod: data.input_method,
      updatedAt: data.updated_at,
    };
  }

  async loadActivePrompt(): Promise<PromptVersion | null> {
    const { data, error } = await this.client
      .from("prompt_versions")
      .select("id, system_prompt")
      .eq("is_active", true)
      .maybeSingle();
    if (error) throw new Error(`loadActivePrompt failed: ${error.code}`);
    return data ? { id: data.id, systemPrompt: data.system_prompt } : null;
  }

  async claimTurn(userId: string, entryId: string): Promise<TurnClaim> {
    const { data, error } = await this.client.rpc("claim_correction_turn", {
      p_user_id: userId,
      p_entry_id: entryId,
    });
    if (error) throw new Error(`claim_correction_turn failed: ${error.code}`);
    return data as TurnClaim;
  }

  async releaseTurn(userId: string, entryId: string): Promise<void> {
    const { error } = await this.client.rpc("release_correction_turn", {
      p_user_id: userId,
      p_entry_id: entryId,
    });
    if (error) throw new Error(`release_correction_turn failed: ${error.code}`);
  }

  async saveCorrection(args: {
    entryId: string;
    expectedUpdatedAt: string;
    result: CorrectionResult;
    events: ErrorEventInput[];
  }): Promise<boolean> {
    const { data, error } = await this.client.rpc("save_correction", {
      p_entry_id: args.entryId,
      p_expected_updated_at: args.expectedUpdatedAt,
      p_corrected_text: args.result.corrected_text,
      p_corrections: args.result.corrections,
      p_events: args.events,
    });
    if (error) throw new Error(`save_correction failed: ${error.code}`);
    return data === true;
  }

  async logCall(log: CallLog): Promise<void> {
    const { error } = await this.client.from("ai_call_logs").insert({
      user_id: log.userId,
      entry_id: log.entryId,
      function_name: this.functionName,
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
