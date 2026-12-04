# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Laneful::OrgClient do
  let(:base) { 'https://api.laneful.net/v1' }
  let(:client) { described_class.new('token') }

  def stub(method, path, response, **opts)
    req = stub_request(method, "#{base}#{path}")
    req = req.with(query: opts[:query]) if opts[:query]
    req = req.with(body: opts[:body].to_json) if opts[:body]
    req.to_return(status: opts.fetch(:status, 200), body: response.to_json,
                  headers: { 'Content-Type' => 'application/json' })
  end

  describe 'workspaces' do
    it 'lists, creates, renames and deletes' do
      stub(:get, '/workspaces', { 'workspaces' => [{ 'workspace_id' => 3, 'name' => 'Main' }], 'next_cursor' => 'n' },
           query: { 'cursor' => 'c', 'limit' => '10', 'filter[name]' => 'Main' })
      list = client.list_workspaces(Laneful::ListWorkspacesParams.new(cursor: 'c', limit: 10, name: 'Main'))
      expect(list.workspaces.first.workspace_id).to eq(3)
      expect(list.next_cursor).to eq('n')

      stub(:post, '/workspaces', { 'workspace_id' => 4, 'name' => 'New' }, body: { 'name' => 'New' })
      expect(client.create_workspace('New').workspace_id).to eq(4)

      stub(:put, '/workspaces', { 'message' => 'ok' }, body: { 'workspace_id' => 4, 'name' => 'R' })
      expect(client.update_workspace(4, 'R').message).to eq('ok')

      stub(:delete, '/workspaces/4', { 'message' => 'ok' })
      expect(client.delete_workspace(4).message).to eq('ok')
    end
  end

  describe 'lanes and tracks' do
    it 'creates IP and relay lanes' do
      stub(:post, '/lanes', { 'lane_id' => 'l1' }, body: { 'title' => 'IP', 'ip_lane' => {} })
      expect(client.create_lane(Laneful::CreateLaneRequest.ip('IP'))).to eq('l1')

      relay = Laneful::RelayLane.new(hostname: 'smtp.example.com', username: 'u', port: 587, use_tls: true,
                                     password: 'p')
      stub(:post, '/lanes', { 'lane_id' => 'l2' },
           body: { 'title' => 'R', 'relay_lane' => { 'hostname' => 'smtp.example.com', 'username' => 'u',
                                                     'port' => 587, 'use_tls' => true, 'password' => 'p' } })
      expect(client.create_lane(Laneful::CreateLaneRequest.relay('R', relay))).to eq('l2')
    end

    it 'lists and gets lanes' do
      stub(:get, '/lanes', { 'lanes' => [{ 'lane_id' => 'l1', 'ip_lane' => { 'ip' => '192.0.2.1' } }] },
           query: { 'type' => 'ip' })
      lane = client.list_lanes(Laneful::ListLanesParams.new(type: 'ip')).lanes.first
      expect(lane.ip_lane.ip).to eq('192.0.2.1')
      expect(lane.relay_lane).to be_nil

      stub(:get, '/lanes/l1', { 'lane_id' => 'l1', 'relay_lane' => { 'hostname' => 'h', 'port' => 25 } })
      expect(client.get_lane('l1').relay_lane.port).to eq(25)
    end

    it 'creates, updates and lists track lanes' do
      stub(:post, '/tracks', { 'track' => { 'track_id' => 't1', 'hourly_limit' => 500, 'tags' => ['a'] } },
           body: { 'title' => 'T', 'lane_ids' => ['l1'], 'tags' => ['a'], 'type' => 'email' })
      track = client.create_track(Laneful::CreateTrackRequest.new(title: 'T', lane_ids: ['l1'], tags: ['a']))
      expect(track.hourly_limit).to eq(500)
      expect(track.tags).to eq(['a'])

      stub(:patch, '/tracks/t1', { 'track' => { 'track_id' => 't1' } },
           body: { 'add_lane_ids' => ['l2'], 'tags' => [] })
      client.update_track('t1', Laneful::UpdateTrackRequest.new(add_lane_ids: ['l2'], tags: []))

      stub(:get, '/tracks/t1/lanes', { 'lanes' => [], 'next_cursor' => '' }, query: { 'limit' => '5' })
      expect(client.list_track_lanes('t1', Laneful::PageParams.new(limit: 5)).next_cursor).to be_nil
    end
  end

  describe 'usage and stats' do
    it 'repeats workspace_ids and parses totals' do
      stub_request(:get, "#{base}/usage/emails?workspace_ids=1&workspace_ids=2&granularity=month")
        .to_return(status: 200, body: { 'total' => { 'sent' => 42 },
                                        'usage' => [{ 'start_date' => '2026-11-01', 'sent' => 42 }] }.to_json)
      usage = client.get_email_usage(Laneful::TimeSeriesParams.new(workspace_ids: [1, 2], granularity: 'month'))
      expect(usage.total_sent).to eq(42)
      expect(usage.usage.first.sent).to eq(42)

      stub(:get, '/stats/emails', { 'total' => { 'sent' => 5, 'delivered' => 4 }, 'stats' => [{ 'clicks' => 1 }] })
      stats = client.get_email_stats
      expect(stats.total.delivered).to eq(4)
      expect(stats.total.start_date).to be_nil
      expect(stats.stats.first.clicks).to eq(1)
    end
  end

  describe 'webhooks' do
    let(:hook) do
      { 'webhook_id' => 9, 'webhook_url' => 'https://example.com/h', 'event_types' => ['bounce'],
        'batch_mode' => true, 'transformation_type' => 'sendgrid' }
    end

    it 'creates with a secret, updates and reads the secret' do
      stub(:post, '/workspaces/1/webhooks', { 'webhook' => hook, 'signing_secret' => 's' },
           body: { 'webhook_url' => 'https://example.com/h', 'event_types' => ['bounce'], 'batch_mode' => true,
                   'transformation_type' => 'sendgrid' })
      created = client.create_webhook(1, Laneful::WebhookConfigRequest.new(
                                           webhook_url: 'https://example.com/h', event_types: ['bounce'],
                                           batch_mode: true, transformation_type: 'sendgrid'
                                         ))
      expect(created.signing_secret).to eq('s')
      expect(created.webhook.webhook_id).to eq(9)

      stub(:get, '/workspaces/1/webhooks', { 'webhooks' => [hook] })
      expect(client.list_webhooks(1).first.batch_mode).to be(true)

      stub(:patch, '/workspaces/1/webhooks/9', { 'webhook' => hook },
           body: { 'webhook_url' => 'https://example.com/h', 'event_types' => [] })
      client.update_webhook(1, 9, Laneful::WebhookConfigRequest.new(webhook_url: 'https://example.com/h'))

      stub(:get, '/workspaces/1/webhooks/9/secret', { 'signing_secret' => 'abc' })
      expect(client.get_webhook_secret(1, 9)).to eq('abc')
    end
  end

  describe 'suppressions and API keys' do
    it 'lists and deletes bounces and unsubscribes' do
      stub(:get, '/workspaces/1/bounces', { 'bounces' => [{ 'email' => 'a@example.com', 'is_hard' => true }] },
           query: { 'email' => 'a@example.com' })
      expect(client.list_bounces(1, Laneful::ListBouncesParams.new(email: 'a@example.com')).bounces.first.is_hard)
        .to be(true)

      stub(:delete, '/workspaces/1/bounces', { 'message' => 'ok' }, body: { 'emails' => ['a@example.com'] })
      client.delete_bounces(1, ['a@example.com'])

      stub(:get, '/workspaces/1/unsubscribes',
           { 'unsubscribes' => [{ 'email' => 'b@example.com',
                                  'unsubscribe_groups' => [{ 'unsubscribe_group_id' => 7, 'name' => 'N' }] }] },
           query: { 'unsubscribe_group_id' => '7' })
      unsub = client.list_unsubscribes(1, Laneful::ListUnsubscribesParams.new(unsubscribe_group_id: 7)).unsubscribes
      expect(unsub.first.unsubscribe_groups.first.unsubscribe_group_id).to eq(7)

      stub(:delete, '/workspaces/1/unsubscribes', { 'message' => 'ok' }, body: { 'emails' => ['b@example.com'] })
      client.delete_unsubscribes(1, ['b@example.com'])
    end

    it 'creates and updates API keys' do
      stub(:post, '/workspaces/1/api_keys', { 'api_key' => { 'api_key_id' => 'k1', 'key' => 'secret' } },
           status: 201, body: { 'name' => 'Main', 'track_id' => 't1', 'allowed_ips' => ['203.0.113.10'] })
      key = client.create_api_key(1, Laneful::ApiKeyRequest.new(name: 'Main', track_id: 't1',
                                                                allowed_ips: ['203.0.113.10']))
      expect(key.key).to eq('secret')

      stub(:get, '/workspaces/1/api_keys', { 'api_keys' => [{ 'api_key_id' => 'k1' }] })
      expect(client.list_api_keys(1).first.key).to be_nil

      stub(:patch, '/workspaces/1/api_keys/k1', { 'api_key' => { 'api_key_id' => 'k1' } },
           body: { 'allowed_ips' => [] })
      client.update_api_key(1, 'k1', Laneful::ApiKeyRequest.new(allowed_ips: []))

      stub(:delete, '/workspaces/1/api_keys/k1', { 'message' => 'ok' })
      client.delete_api_key(1, 'k1')
    end
  end

  describe 'analytics' do
    it 'parses fleet radar, queue depth and Google Postmaster data' do
      stub(:get, '/analytics/radar/domain-fleet',
           { 'domains' => [{ 'domain' => 'example.com', 'workspace_id' => nil, 'health' => 'watch',
                             'reasons' => [{ 'source' => 'event_spam', 'band' => 'watch' }] }] },
           query: { 'days' => '7' })
      entry = client.list_domain_fleet_radar(Laneful::ListDomainFleetRadarParams.new(days: 7)).domains.first
      expect(entry.workspace_id).to be_nil
      expect(entry.reasons.first.metric).to be_nil

      stub(:get, '/analytics/queue-depth',
           { 'enabled' => true, 'complete' => false, 'tracks' => { 't1' => { 'total' => 12, 'isp' => { 'gmail' => 10 } } } },
           query: { 'track_id' => 't1' })
      expect(client.get_queue_depth('t1').tracks['t1'].isp['gmail']).to eq(10)

      stub(:get, '/analytics/google-postmaster/domain-stats', { 'domain_stats' => [{ 'dmarc_success_rate' => 99.5 }] })
      expect(client.list_google_postmaster_domain_stats.domain_stats.first.dmarc_success_rate).to eq(99.5)

      stub(:get, '/analytics/google-postmaster/compliance-reports',
           { 'compliance_reports' => [{ 'status' => 'COMPLIANT' }] }, query: { 'latest_only' => 'true' })
      reports = client.list_google_postmaster_compliance_reports(Laneful::GooglePostmasterParams.new(latest_only: true))
      expect(reports.compliance_reports.first.status).to eq('COMPLIANT')
    end
  end

  describe 'domains and errors' do
    it 'parses DNS records from verify_domain' do
      stub(:post, '/workspaces/1/domains/example.com/verify',
           { 'domain' => 'example.com', 'dns_records' => [{ 'purpose' => 'dmarc', 'name' => '_dmarc.example.com.',
                                                            'status' => 'missing', 'reports_to_laneful' => false }] })
      record = client.verify_domain(1, 'example.com').dns_records.first
      expect(record.status).to eq('missing')
      expect(record.reports_to_laneful).to be(false)
    end

    it 'raises ApiException with the status code' do
      stub(:post, '/workspaces/1/domains/example.com/verify', { 'error' => 'DNS lookups unavailable' }, status: 503)
      expect { client.verify_domain(1, 'example.com') }.to raise_error(Laneful::ApiException) { |error|
        expect(error.status_code).to eq(503)
        expect(error.error_message).to eq('DNS lookups unavailable')
      }
    end

    {
      'a validation message' => [400, { 'message' => 'request body has an error' }, 'request body has an error'],
      'a lane error code and message' => [400, { 'error' => 'relay_auth_failed', 'message' => 'SMTP authentication failed' },
                                          'relay_auth_failed: SMTP authentication failed'],
      'a not-found error' => [404, { 'code' => 404, 'error' => 'Workspace not found' }, 'Workspace not found']
    }.each do |name, (status, body, expected)|
      it "reads #{name}" do
        stub(:delete, '/workspaces/9', body, status: status)
        expect { client.delete_workspace(9) }.to raise_error(Laneful::ApiException) { |error|
          expect(error.status_code).to eq(status)
          expect(error.error_message).to eq(expected)
        }
      end
    end
  end

  it 'defaults to the organization API host' do
    expect(described_class::DEFAULT_BASE_URL).to eq('https://api.laneful.net')
    expect(client.base_url).to eq('https://api.laneful.net')
    expect(described_class.new('token', base_url: 'http://localhost:8080').base_url).to eq('http://localhost:8080')
  end

  it 'keeps sending and organization methods on separate clients' do
    expect(Laneful::Client.method_defined?(:list_domains)).to be(false)
    expect(described_class.method_defined?(:send_email)).to be(false)
  end

  it 'sends skip_suppressions and exposes drop reasons' do
    expect(Laneful::MailSettings.new(skip_suppressions: true).to_hash).to eq('skip_suppressions' => true)
    expect(Laneful::DropReason::SUPPRESSED).to eq('suppressed')
  end
end
